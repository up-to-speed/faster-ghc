-- | GHC's phase for a `.cmm` file, with a tap between the parser and the passes, where GHC has no hook.
--
-- A copy of `runPhase (T_Cmm ..)` in GHC.Driver.Pipeline.Execute and of `hscCompileCmmFile` in GHC.Driver.Main, without
-- what only `-finfo-table-map` needs.
module CmmFile (compile) where

import qualified Data.Set as S
import Data.Word (Word64)

import GHC.Cmm (CmmGroup)
import GHC.Cmm.Info (cmmToRawCmm)
import GHC.Cmm.Info.Build (emptySRT)
import GHC.Cmm.Parser (parseCmmFile)
import GHC.Cmm.Pipeline (cmmPipeline)
import qualified GHC.Data.Stream as Stream
import GHC.Driver.CodeOutput (codeOutput)
import GHC.Driver.Config.Cmm (initCmmConfig)
import GHC.Driver.Config.Cmm.Parser (initCmmParserConfig)
import GHC.Driver.Env.Types
import GHC.Driver.Env (hsc_home_unit, hsc_units)
import GHC.Driver.Errors.Types (GhcMessage (..))
import GHC.Driver.Hooks (cmmToRawCmmHook)
import GHC.Driver.Pipeline.Execute (compileStub, hscPostBackendPhase, phaseOutputFilenameNew)
import GHC.Driver.Pipeline.Monad (PipeEnv (..))
import GHC.Driver.Session
import GHC.Types.ForeignStubs (ForeignStubs (NoStubs))
import GHC.Types.SourceError (throwErrors)
import GHC.Types.SourceFile (HscSource (HsSrcFile))
import GHC.Unit.Home (mkHomeModule)
import GHC.Unit.Module

import Cmm (Seen (..))

-- | Compiles a preprocessed file. `seen` gets what the parser made of it, with GHC's unique counter before and after the
-- passes. Returns what `runPhase` does: objects of C stubs, and the assembly file.
compile :: IO Word64 -> (Seen CmmGroup -> IO ()) -> PipeEnv -> HscEnv -> FilePath -> IO ([FilePath], FilePath)
compile counter seen pipe env input = do
  output <- phaseOutputFilenameNew (hscPostBackendPhase HsSrcFile (backend dflags)) pipe env Nothing
  (_, errors, parsed) <- parseCmmFile (initCmmParserConfig dflags) m home input
  (cmm, _) <- maybe (throwErrors (GhcPsMessage <$> errors)) return parsed
  before <- counter
  -- One declaration at a time, so that the passes don't reorder them.
  done <- concat <$> mapM (\d -> snd <$> cmmPipeline logger (initCmmConfig dflags) (emptySRT m) [d]) cmm
  after <- counter
  let stream = Stream.yield done
  raw <- maybe (cmmToRawCmm logger (targetProfile dflags) stream) (\h -> h dflags Nothing stream) (cmmToRawCmmHook (hsc_hooks env))
  seen (Seen before after cmm)
  (_, (_, stub), _, _) <-
    codeOutput logger (hsc_tmpfs env) (hsc_llvm_config env) dflags (hsc_units env) m output location (const NoStubs) [] S.empty raw
  objects <- mapM (compileStub env) stub
  return (maybe [] pure objects, output)
  where
    dflags = hsc_dflags env
    logger = hsc_logger env
    home = hsc_home_unit env
    m = mkHomeModule home (mkModuleName ("Cmm$" ++ src_filename pipe))
    no what = error ("no " ++ what ++ " file for a .cmm file")
    location = ModLocation
      { ml_hs_file = Just (src_filename pipe), ml_hi_file = no "hi", ml_obj_file = no "object", ml_dyn_obj_file = no "object"
      , ml_dyn_hi_file = no "hi", ml_hie_file = no "hie" }
