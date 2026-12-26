-- | GHC's back end for one module, which also keeps what passes between its first stages: from tidied Core through CorePrep and
-- CoreToStg to the final STG.
--
-- GHC has no hooks there, so `compile` is a copy of `runHscBackendPhase` (GHC.Driver.Pipeline.Execute), `hscGenHardCode` and
-- `myCoreToStg` (GHC.Driver.Main), 9.8.4, without what profiling, the JavaScript back end and GHCi need. Nothing is evaluated before GHC
-- evaluates it: CorePrep doesn't run until the STG passes ask for its result.
module Backend (Kept (..), compile) where

import Control.Exception (evaluate)
import Control.Monad
import Data.IORef
import Data.Maybe (fromMaybe, maybeToList)
import Data.Word (Word64)
import System.IO.Unsafe (unsafeInterleaveIO)

import GHC.Builtin.Names (bignatFromWordListName)
import GHC.Cmm.Info (cmmToRawCmm)
import GHC.Core (CoreProgram)
import GHC.Core.TyCon (isDataTyCon)
import GHC.CoreToStg (coreToStg)
import GHC.CoreToStg.Prep (CorePrepConfig (..), corePrepPgm, mkConvertNumLiteral)
import GHC.Driver.CodeOutput (codeOutput)
import GHC.Driver.Config.CoreToStg (initCoreToStgOpts)
import GHC.Driver.Config.CoreToStg.Prep (initCorePrepConfig, initCorePrepPgmConfig)
import GHC.Driver.Config.Stg.Pipeline (initStgPipelineOpts)
import GHC.Driver.Env (hsc_home_unit, hsc_units)
import GHC.Driver.Env.Types
import GHC.Driver.Hooks
import GHC.Driver.Main (doCodeGen, hscMaybeWriteIface)
import GHC.Driver.Pipeline (compileForeign, hscPostBackendPhase, phaseOutputFilenameNew)
import GHC.Driver.Pipeline.Execute (compileStub)
import GHC.Driver.Pipeline.Monad (PipeEnv)
import GHC.Driver.Session
import GHC.ForeignSrcLang (ForeignSrcLang)
import GHC.Iface.Make (mkFullIface)
import GHC.Stg.InferTags.TagSig (StgCgInfos, seqTagSig)
import GHC.Stg.Pipeline (stg2stg)
import GHC.Stg.Syntax (StgTopBinding)
import GHC.StgToCmm.Types (CmmCgInfos (..))
import GHC.Tc.Utils.Env (lookupGlobal)
import GHC.Types.ForeignStubs (appendStubC)
import GHC.Types.SourceFile (HscSource)
import GHC.Types.TyThing (TyThing)
import GHC.Types.Unique.FM (seqEltsUFM)
import GHC.Unit.Home (isHomeUnitInstanceOf)
import GHC.Unit.Home.ModInfo (HomeModLinkable, emptyHomeModInfoLinkable)
import GHC.Unit.Module
import GHC.Unit.Module.ModGuts (CgGuts (..))
import GHC.Unit.Module.ModIface (ModIface)
import GHC.Unit.Module.Status (HscBackendAction (..))
import GHC.Utils.Error (withTiming)
import GHC.Utils.Misc (seqList)
import GHC.Utils.Outputable (brackets, ppr, text, (<+>))

import Out (uniqueCounter)

-- | What a run of the back end kept. The numbers are GHC's unique counter.
data Kept = Kept
  { beforePrep :: Word64
  , bigNat :: Maybe TyThing  -- ^ The function that CorePrep makes big numbers with. The packages up to ghc-bignum don't have it.
  , gap :: IORef (Word64, Word64)
    -- ^ If CorePrep is the first to look at that function: where the counter was, and how far reading the function's type moved it.
  , prepared :: CoreProgram
  , afterPrep :: IORef Word64
  , initial :: [StgTopBinding]  -- ^ What CoreToStg made.
  }

-- | `runHscBackendPhase` for a module that has code.
compile :: (Kept -> IO ()) -> PipeEnv -> HscEnv -> HscSource -> ModLocation -> HscBackendAction
        -> IO ([FilePath], ModIface, HomeModLinkable, FilePath)
compile keep pipe_env hsc_env src_flavour location result = do
  let dflags = hsc_dflags hsc_env
      logger = hsc_logger hsc_env
      next_phase = hscPostBackendPhase src_flavour (backend dflags)
      unknown = [n | (n, f) <- [("-fbyte-code-and-object-code", Opt_ByteCodeAndObjectCode), ("-fprof-late", Opt_ProfLateCcs)], gopt f dflags]
  unless (null unknown) $ fail ("stages: the stages tidy, prep and stg0 don't know " ++ unwords unknown)
  output_fn <- phaseOutputFilenameNew next_phase pipe_env hsc_env (Just location)
  (outputFilename, mStub, foreign_files, stg_infos, cg_infos) <-
    hscGenHardCode keep hsc_env (hscs_guts result) (hscs_mod_location result) output_fn
  final_iface <- mkFullIface hsc_env (hscs_partial_iface result) stg_infos cg_infos
  hscMaybeWriteIface logger dflags False final_iface (hscs_old_iface_hash result) (hscs_mod_location result)
  stub_o <- mapM (compileStub hsc_env) mStub
  foreign_os <- mapM (uncurry (compileForeign hsc_env)) foreign_files
  return (maybeToList stub_o ++ foreign_os, final_iface, emptyHomeModInfoLinkable, outputFilename)

hscGenHardCode :: (Kept -> IO ()) -> HscEnv -> CgGuts -> ModLocation -> FilePath
               -> IO (FilePath, Maybe FilePath, [(ForeignSrcLang, FilePath)], Maybe StgCgInfos, Maybe CmmCgInfos)
hscGenHardCode keep hsc_env cgguts location output_filename = do
  let CgGuts { cg_module = this_mod, cg_binds = core_binds, cg_ccs = local_ccs, cg_tycons = tycons, cg_foreign = foreign_stubs0
             , cg_foreign_files = foreign_files, cg_dep_pkgs = dependencies, cg_hpc_info = hpc_info } = cgguts
      dflags = hsc_dflags hsc_env
      logger = hsc_logger hsc_env
      data_tycons = filter isDataTyCon tycons
  -- This reads the interface of GHC.Num.BigNat if that hasn't happened yet, and each new name in it takes a number.
  cp_cfg <- initCorePrepConfig hsc_env
  moved <- newIORef (0, 0)
  let home_unit = hsc_home_unit hsc_env
      watched name = lookupGlobal hsc_env name >>= \x -> unsafeInterleaveIO $ do
        from <- uniqueCounter
        evaluate x <* (uniqueCounter >>= \to -> when (to /= from) $ writeIORef moved (from, to - from))
  big <- if any (isHomeUnitInstanceOf home_unit) [primUnitId, bignumUnitId] then return Nothing else Just <$> watched bignatFromWordListName
  convert <- mkConvertNumLiteral (targetPlatform dflags) home_unit (\_ -> return $ fromMaybe (error "bigNat") big)
  before <- uniqueCounter
  after <- newIORef 0
  prepd_binds <- do
    binds <- corePrepPgm logger cp_cfg { cp_convertNumLit = convert } (initCorePrepPgmConfig dflags []) this_mod location core_binds data_tycons
    -- When somebody asks for the program, CorePrep runs, and the counter is noted at its end.
    unsafeInterleaveIO $ evaluate binds <* (uniqueCounter >>= writeIORef after)
  let (stg_binds0, denv, (caf_ccs, caf_cc_stacks)) = coreToStg (initCoreToStgOpts dflags) this_mod location prepd_binds
  (stg_binds_with_deps, stg_cg_infos) <-
    withTiming logger (text "CoreToStg" <+> brackets (ppr this_mod)) (\(a, tag_env) -> a `seqList` seqEltsUFM seqTagSig tag_env) $
      stg2stg logger [] (initStgPipelineOpts dflags False) this_mod stg_binds0
  keep (Kept before big moved prepd_binds after stg_binds0)
  let (stg_binds, _) = unzip stg_binds_with_deps
  cmms <- doCodeGen hsc_env this_mod denv data_tycons (local_ccs ++ caf_ccs, caf_cc_stacks) stg_binds hpc_info
  rawcmms <- case cmmToRawCmmHook (hsc_hooks hsc_env) of
    Nothing -> cmmToRawCmm logger (targetProfile dflags) cmms
    Just h -> h dflags (Just this_mod) cmms
  (output, (_, stub_c), foreign_fps, cmm_cg_infos) <-
    codeOutput logger (hsc_tmpfs hsc_env) (hsc_llvm_config hsc_env) dflags (hsc_units hsc_env) this_mod output_filename location
      (\st -> foreign_stubs0 `appendStubC` mempty `appendStubC` cgIPEStub st) foreign_files dependencies rawcmms
  return (output, stub_c, foreign_fps, Just stg_cg_infos, Just cmm_cg_infos)
