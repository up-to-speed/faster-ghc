{-# LANGUAGE GADTs #-}
{-# LANGUAGE LambdaCase #-}
-- | Keeps what passes the boundaries between GHC's back-end stages, and writes it out once GHC is done with the module.
--
-- GHC hands out unique numbers when something first looks at them, and the order of a procedure's blocks is the order
-- of their numbers. So nothing here looks into a group before GHC's own passes have, and nothing is written while
-- the module is being compiled. Modules must be compiled one after the other.
module Taps (Tap, stages, dir, new, stageNames, isStage, install, writeTrees, finish) where

import Control.DeepSeq (force)
import Control.Exception (evaluate)
import Control.Monad
import Control.Monad.IO.Class (liftIO)
import Data.Char (isDigit)
import Data.IORef
import Data.Maybe (fromMaybe, isJust, listToMaybe, maybeToList)
import Data.Word (Word64)
import System.Directory (doesFileExist, removeFile)
import System.Environment (lookupEnv)
import System.Exit
import System.FilePath
import System.IO
import System.Process (readProcessWithExitCode)

import GHC.Builtin.Names (gHC_PRIM)
import GHC.Cmm (CmmGroup, RawCmmGroup)
import GHC.Cmm.Config
import GHC.Cmm.Info (cmmToRawCmm)
import GHC.Core.Opt.Monad (getHscEnv)
import GHC.Core.Opt.Pipeline.Types (CoreToDo (..))
import GHC.Core.TyCon (isDataTyCon)
import GHC.Data.Stream (Stream, StreamS (..), runStream, yield)
import GHC.Driver.Backend (backendGeneratesCode)
import GHC.Driver.Config.Cmm (initCmmConfig)
import GHC.Driver.Config.Diagnostic (initDiagOpts, initPrintConfig)
import GHC.Driver.Config.StgToCmm (initStgToCmmConfig)
import GHC.Driver.Env (hptCompleteSigs, hscEPS, lookupType, runHsc)
import GHC.Driver.Env.Types
import GHC.Driver.Errors (printOrThrowDiagnostics)
import GHC.Driver.Errors.Types (hoistDsMessage)
import GHC.Driver.Hooks
import GHC.Driver.Main (hscSimplify', hscTidy, ioMsgMaybe)
import GHC.Driver.Pipeline.Execute (runPhase)
import GHC.Driver.Pipeline.Monad (PipeEnv (..))
import GHC.Driver.Pipeline.Phases
import GHC.Driver.Plugins
import GHC.Driver.Session
import GHC.Hs (HsGroup, HsParsedModule (..))
import GHC.Hs.Extension (GhcRn)
import GHC.Iface.Make (mkPartialIface)
import GHC.Iface.Tidy (mkBootModDetailsTc)
import GHC.Tc.Types (FrontendResult (..), TcGblEnv (..))
import GHC.Types.Avail (availsToNameSet)
import GHC.Types.CompleteMatch (CompleteMatch)
import GHC.Types.HpcInfo (isHpcUsed)
import GHC.Types.Error (emptyMessages, unionMessages)
import GHC.Types.Name.Env
import GHC.Types.SourceFile (HscSource (..))
import GHC.Types.Unique.FM (nonDetUFMToList)
import GHC.Unit.External (ExternalPackageState (..))
import GHC.Unit.Module
import GHC.Unit.Module.ModGuts
import GHC.Unit.Module.ModIface (mi_hpc, mi_usages, mi_used_th)
import GHC.Unit.Module.ModSummary (ModSummary (..), ms_mod)
import GHC.Unit.Module.Status (HscBackendAction (..))

import Backend (Kept (..))
import qualified Backend
import qualified Checks
import qualified Cmm
import qualified CmmFile
import CodeGen (Node, codeGen)
import qualified Core
import qualified Lookups
import qualified NewIface
import qualified Solve
import qualified Deriv
import qualified Deriving
import qualified Desugar
import Out (uniqueCounter)
import qualified Stg
import qualified Syntax

data Tap = Tap
  { stages :: [String], dir :: FilePath
  , each :: [String]  -- ^ A command for the files of each module, which are deleted then; or nothing.
  , runs :: IORef [Run]
  , written :: IORef [FilePath]  -- ^ The module's files so far.
  , waiting :: IORef [FilePath]  -- ^ Files for the command, whose object file isn't there yet.
  , groups :: IORef [HsGroup GhcRn]  -- ^ What the renamer made of the module so far, the last first.
  , trees :: IORef [HscEnv -> IO ()]  -- ^ How to write the module's syntax trees.
  , kept :: IORef (Maybe Kept)  -- ^ What the module was between its first back-end stages.
  , checked :: IORef (Maybe (ModSummary, TcGblEnv, Bool))  -- ^ What the type checker made of the module, and whether that is safe.
  , guts :: IORef (Maybe ModGuts)  -- ^ The module after all passes over Core.
  , began :: IORef (Maybe (Word64, [CompleteMatch]))  -- ^ GHC's counter and the visible `COMPLETE` pragmas when the desugarer began.
  }

-- | One run of the back end. With `-dynamic-too` a module has two.
data Run = Run
  { module_ :: Maybe Module, dynamic :: Bool, options :: Cmm.Options, nodes :: IORef [Node]
  , stg :: Maybe Stg.Program, cmm :: [Cmm.Seen CmmGroup], raw :: [Cmm.Seen RawCmmGroup] }

stageNames :: [String]
stageNames = ["ps", "rn", "tc", "generated", "deriving", "solve", "dsraw", "ds", "passes", "counts", "simpl", "checks", "lookups", "iface", "tidy", "prep", "stg0", "stg", "cmm", "rawcmm"]

-- | Whether a stage has this name. @p07@ is the program before pass 7 of the optimiser, or after the last pass. Unlike with the stage @passes@, nothing has looked at the program before
-- it is written, so what the passes before have looked at has the numbers of a normal compilation.
isStage, isPass :: String -> Bool
isStage s = s `elem` stageNames || isPass s
isPass = \case { ['p', a, b] -> isDigit a && isDigit b; _ -> False }

new :: [String] -> FilePath -> [String] -> IO Tap
new s d e = Tap s d e <$> newIORef [] <*> newIORef [] <*> newIORef [] <*> newIORef [] <*> newIORef [] <*> newIORef Nothing
  <*> newIORef Nothing <*> newIORef Nothing <*> newIORef Nothing

install :: Tap -> HscEnv -> HscEnv
install tap env = watched { hsc_hooks = (hsc_hooks env)
  { stgToCmmHook = Just $ \cfg denv tycons ccs binds hpc ->
      watch (\g r -> r { cmm = g : cmm r }) $ do
        liftIO $ onRun (\r -> r { stg = Just (Stg.Program cfg tycons binds) })
        supply <- liftIO $ readIORef (runs tap) >>= maybe (newIORef []) (return . nodes) . listToMaybe
        codeGen supply logger (hsc_tmpfs env) cfg denv tycons ccs binds hpc
  , cmmToRawCmmHook = Just $ \dflags m groups -> do
      -- Called once at the start of a run, before anything asks for a group.
      let c = initCmmConfig dflags
          o = Cmm.Options (cmmExternalDynamicRefs c) (cmmOptControlFlow c || cmmOptElimCommonBlks c || cmmOptSink c)
      supply <- newIORef []
      modifyIORef' (runs tap) (Run m (dynamicNow dflags) o supply Nothing [] [] :)
      watch (\g r -> r { raw = g : raw r }) <$> cmmToRawCmm logger (targetProfile dflags) groups
  , runPhaseHook = Just $ PhaseHook $ \p -> case p of
      T_HscBackend pipe e _ src loc action -> backEnd pipe e src loc action (runPhase p) <* flush tap "" <* syntax e <* interface e action <* cores e action <* handOver tap
      T_Cmm pipe e input ->
        CmmFile.compile uniqueCounter (\g -> onRun (\r -> r { cmm = [g] })) pipe e input <* flush tap (takeFileName (src_basename pipe)) <* handOver tap
      T_HscPostTc e sm (FrontendTypecheck tc) warnings old
        | any wants ["dsraw", "counts"], ms_mod sm /= gHC_PRIM, ms_hsc_src sm == HsSrcFile, backendGeneratesCode (backend (hsc_dflags e)) ->
            runHsc e (postTc e sm tc warnings old)
      _ -> runPhase p
  } }
  where
    logger = hsc_logger env
    wants s = s `elem` stages tap
    output m s = output' m s s
    output' m extension s write = when (wants s) $ do
      let f = dir tap </> moduleNameString (moduleName m) <.> extension
      () <- write f
      modifyIORef' (written tap) (f :)
    -- What the front end and the passes over Core make. The plugin is there only if somebody asks.
    watched
      | any isPass (stages tap) || any wants ["ps", "rn", "tc", "generated", "deriving", "solve", "ds", "passes", "counts", "simpl", "checks", "lookups", "iface"] =
          -- Otherwise a plugin makes every module unsafe, and safe ones can't import it.
          env { hsc_dflags = gopt_set (hsc_dflags env) Opt_PluginTrustworthy
              , hsc_plugins = (hsc_plugins env) { staticPlugins = StaticPlugin (PluginWithArgs plugin []) : staticPlugins (hsc_plugins env) } }
      | otherwise = env
    plugin = defaultPlugin
      { installCoreToDos = \_ todos -> return (if any wants ["ds", "simpl", "checks", "lookups", "iface"] then [see "ds"] ++ parts todos ++ [see "simpl"] else parts todos)
      , parsedResultAction = \_ sm r -> do
          liftIO $ tree "ps" sm $ \f _ -> Syntax.writeParsed f (ms_mod sm) (hpm_module (parsedResultModule r))
          return r
      , renamedResultAction = \_ g decls -> do
          before <- length <$> liftIO (readIORef (groups tap))
          -- Those after the first are called `<Module>.<number>`.
          let file stage = dir tap </> moduleNameString (moduleName (tcg_mod g)) <> (if before == 0 then "" else '.' : show before) <.> stage
              first stage write = when (wants stage && tcg_src g == HsSrcFile) $ do
                () <- write (file stage) g decls
                there <- liftIO (doesFileExist (file stage))
                when there $ liftIO $ modifyIORef' (written tap) (file stage :)
          first "deriving" Deriving.writeDeriving
          first "solve" Solve.writeSolved
          (g, decls) <$ liftIO (modifyIORef' (groups tap) (decls :))
      , typeCheckResultAction = \_ sm g -> do
          let f = dir tap </> moduleNameString (moduleName (ms_mod sm)) <.> "generated"
          when (wants "generated" && ms_hsc_src sm == HsSrcFile) $ Deriv.writeGenerated f g >> liftIO (modifyIORef' (written tap) (f :))
          g <$ liftIO (typechecked sm g >> when (wants "iface") (readIORef (tcg_safe_infer g) >>= \ok -> writeIORef (checked tap) (Just (sm, g, ok))))
      , pluginRecompile = purePlugin }
    -- The module itself comes after its `hs-boot` file, which has the same name.
    tree s sm write = when (wants s) $ modifyIORef' (trees tap) ((\e -> output' (ms_mod sm) (if ms_hsc_src sm == HsBootFile then "hi-boot." ++ s else s) s (`write` e)) :)
    typechecked sm g = do
      now <- uniqueCounter
      let m = ms_mod sm
      decls <- reverse <$> readIORef (groups tap)
      writeIORef (groups tap) []
      keep <- readIORef (tcg_keep g)
      tree "rn" sm $ \f _ -> Syntax.writeRenamed f m $
        Syntax.Renamed decls (tcg_rn_imports g) (nonDetUFMToList (tcg_fix_env g))
      writeIORef (began tap) Nothing
      tree "tc" sm $ \f e -> do
        eps <- hscEPS e
        (start, seen) <- fromMaybe (now, completes e g eps) <$> readIORef (began tap)
        Syntax.writeTypechecked f m $
          Syntax.Typechecked start (\n -> maybe (lookupType e n) (return . Just) (lookupNameEnv (tcg_type_env g) n))
            (tcg_ev_binds g) (tcg_binds g) (tcg_rules g) (tcg_fords g) (tcg_imp_specs g) keep (availsToNameSet (tcg_exports g))
            (tcg_tcs g) (tcg_insts g) (tcg_fam_insts g) (tcg_patsyns g) (tcg_complete_matches g) (checker (ms_hspp_opts sm) seen)
    checker flags = Syntax.Checker [ name | (name, f) <- checks, wopt f flags ] [maxPmCheckModels flags, maxUncoveredPatterns flags]
    checks =
      [ ("incomplete-patterns", Opt_WarnIncompletePatterns), ("incomplete-uni-patterns", Opt_WarnIncompleteUniPatterns)
      , ("incomplete-record-updates", Opt_WarnIncompletePatternsRecUpd), ("overlapping-patterns", Opt_WarnOverlappingPatterns)
      , ("redundant-bang-patterns", Opt_WarnRedundantBangPatterns) ]
    -- As in `mkDsEnvsFromTcGbl`.
    completes e g eps = hptCompleteSigs e ++ tcg_complete_matches g ++ eps_complete_matches eps
    -- `hscDesugarAndSimplify`, for a module that code is made for, with our copy of the desugarer.
    postTc e sm tc warnings old = do
      liftIO $ do
        -- With `WARM` in the environment: two runs before the one that is dumped read what the desugarer wants from interface files, so that its numbers
        -- are its own. The second of them sees the `COMPLETE` pragmas of the files that the first opened.
        warm <- isJust <$> lookupEnv "WARM"
        when warm $ replicateM_ 2 $ do
          wrappers <- readIORef (tcg_next_wrapper_num tc)
          _ <- Desugar.deSugar (\_ -> return ()) e (ms_location sm) tc
          writeIORef (tcg_next_wrapper_num tc) wrappers
        eps <- hscEPS e
        start <- uniqueCounter
        writeIORef (began tap) (Just (start, completes e tc eps))
      liftIO $ when (wants "counts") (writeFile (dir tap </> moduleNameString (moduleName (ms_mod sm)) <.> "counts") "") >> count (ms_mod sm) "desugarer"
      guts <- ioMsgMaybe $ hoistDsMessage $ Desugar.deSugar (undone e) e (ms_location sm) tc
      -- `getDiagnostics` and `clearDiagnostics`
      w <- Hsc $ \_ ws -> return (ws, emptyMessages)
      let flags = hsc_dflags e
      liftIO $ printOrThrowDiagnostics logger (initPrintConfig flags) (initDiagOpts flags) (unionMessages warnings w)
      plugins <- liftIO $ readIORef (tcg_th_coreplugins tc)
      simplified <- hscSimplify' plugins guts
      liftIO $ count (ms_mod sm) "tidying"
      (cg, details) <- liftIO $ hscTidy e simplified
      liftIO $ count (ms_mod sm) "interface"
      partial <- liftIO $ evaluate (force (mkPartialIface e (cg_binds cg) details sm simplified))
      liftIO $ count (ms_mod sm) "back end"
      return (HscRecomp cg (ms_location sm) partial old)
    -- With the stage `counts`: GHC's counter of unique numbers before each step. Nothing looks at the program then, so every step takes the numbers that it always
    -- takes, some of them later than one would think.
    count m step = when (wants "counts") $ uniqueCounter >>= \n -> appendFile (dir tap </> moduleNameString (moduleName m) <.> "counts") (show n ++ " " ++ step ++ "\n")
    undone e g = output (mg_module g) "dsraw" $ \f -> hscEPS e >>= \eps -> Core.writeGuts f "dsraw" (hsc_dflags e) (eps_fam_inst_env eps) g
    syntax = writeTrees tap
    see s = CoreDoPluginPass ("stages: " ++ s) $ \g -> do
      flags <- getDynFlags
      eps <- getHscEnv >>= liftIO . hscEPS
      liftIO $ output (mg_module g) s $ \f -> Core.writeGuts f s flags (eps_fam_inst_env eps) g
      when (s == "simpl") $ liftIO $ output (mg_module g) "checks" $ \f -> Checks.writeChecks f g
      env <- getHscEnv
      when (s == "simpl") $ liftIO $ output (mg_module g) "lookups" $ \f -> Lookups.writeLookups env f g
      when (s == "simpl" && wants "iface") $ liftIO $ writeIORef (guts tap) (Just g)
      return g
    -- With the stage `passes`: `M.p00`, `M.p01`, .. are what each pass of the optimiser gets, and the last one what the last pass makes.
    parts todos
      | wants "passes" || any isPass (stages tap) = let ps = flat todos in concat [ [input i p, p] | (i, p) <- zip [0 ..] ps ] ++ [input (length ps) CoreDoNothing]
      | wants "counts" = let ps = flat todos in concat [ [CoreDoPluginPass "stages: counts" $ \g -> g <$ liftIO (count (mg_module g) ("pass " ++ show (i :: Int))), p] | (i, p) <- zip [0 ..] ps ]
      | otherwise = todos
    flat = concatMap $ \case { CoreDoPasses ps -> flat ps; CoreDoNothing -> []; p -> [p] }
    input :: Int -> CoreToDo -> CoreToDo
    input i p = CoreDoPluginPass ("stages: before pass " ++ show i) $ \g -> do
      let name = "p" ++ [ '0' | i < 10 ] ++ show i
      when (wants "passes" || wants name) $ do
        flags <- getDynFlags
        eps <- getHscEnv >>= liftIO . hscEPS
        liftIO $ output' (mg_module g) name (if wants "passes" then "passes" else name) $ \f -> Core.writePass f p flags (moduleEnvKeys (eps_PIT eps)) g
      return g
    backEnd pipe e src loc action usual = case action of
      HscRecomp {} | any wants ["tidy", "prep", "stg0"] -> Backend.compile (writeIORef (kept tap) . Just) pipe e src loc action
      _ -> usual
    -- What the interface file is made of. Tidying takes unique numbers, so this stage can't be combined with the back end's.
    interface e action = do
      c <- readIORef (checked tap)
      k <- readIORef (guts tap)
      writeIORef (checked tap) Nothing
      writeIORef (guts tap) Nothing
      case (action, c, k) of
        (HscRecomp {}, Just (sm, t, ok), Just g) -> output (mg_module g) "iface" $ \f -> do
          (_, details) <- hscTidy e g
          NewIface.writeInputs f e sm t (NewIface.Module' (mg_used_th g) (mg_usages g) (mg_fix_env g) (isHpcUsed (mg_hpc_info g)) (mg_warns g) ok) details
        (HscUpdate i, Just (sm, t, ok), _) | ms_hsc_src sm == HsBootFile -> output' (ms_mod sm) "hi-boot.iface" "iface" $ \f -> do
          details <- mkBootModDetailsTc (hsc_logger e) t
          NewIface.writeInputs f e sm t (NewIface.Module' (mi_used_th i) (mi_usages i) (tcg_fix_env t) (mi_hpc i) (tcg_warns t) ok) details
        _ -> return ()
    -- What the back end got, and what CorePrep and CoreToStg made of it.
    cores e action = readIORef (kept tap) >>= \k -> writeIORef (kept tap) Nothing >> case (action, k) of
      (HscRecomp { hscs_guts = g }, Just x) -> do
        let m = cg_module g
            now s = if dynamicNow (hsc_dflags e) then "dyn." ++ s else s
            data_ = filter isDataTyCon (cg_tycons g)
        after <- readIORef (afterPrep x)
        moved <- readIORef (gap x)
        output' m (now "tidy") "tidy" $ \f -> Core.writeCgGuts f "tidy" m (beforePrep x) moved (cg_tycons g) (cg_binds g) (Core.prepKnows ++ maybeToList (bigNat x))
        output' m (now "prep") "prep" $ \f -> Core.writeCgGuts f "prep" m after (0, 0) (cg_tycons g) (prepared x) []
        output' m (now "stg0") "stg0" $ \f -> Stg.writeStg0 f m (initStgToCmmConfig (hsc_dflags e) m) data_ (initial x)
      _ -> return ()
    -- Passes a stream on and keeps its items, with GHC's unique counter before and after its user had each one.
    watch :: (Cmm.Seen a -> Run -> Run) -> Stream IO a b -> Stream IO a b
    watch keep = go . runStream
      where
        go (Done r) = return r
        go (Effect m) = liftIO m >>= go
        go (Yield a rest) = do
          before <- liftIO uniqueCounter
          yield a
          after <- liftIO uniqueCounter
          liftIO $ onRun (keep (Cmm.Seen before after a))
          go rest
    onRun :: (Run -> Run) -> IO ()
    onRun f = modifyIORef' (runs tap) $ \case
      r : rs -> f r : rs
      [] -> []

-- | Writes the syntax trees that wait. For a module that GHC refuses or makes no code for, nothing else does.
writeTrees :: Tap -> HscEnv -> IO ()
writeTrees tap e = readIORef (trees tap) >>= mapM_ ($ e) . reverse >> writeIORef (trees tap) []

flush :: Tap -> String -> IO ()
flush tap title = do
  rs <- readIORef (runs tap)
  writeIORef (runs tap) []
  forM_ (reverse rs) $ \r -> do
    let path = dir tap </> maybe title (moduleNameString . moduleName) (module_ r) ++ (if dynamic r then ".dyn" else "")
        write stage f = when (stage `elem` stages tap) $ f (path <.> stage) >> modifyIORef' (written tap) (path <.> stage :)
    forM_ ((,) <$> module_ r <*> stg r) $ \(m, p) -> write "stg" $ \f -> Stg.writeStg f m p
    write "cmm" $ \f -> Cmm.writeCmm f (options r) (nodes r) (module_ r) (reverse (cmm r))
    write "rawcmm" $ \f -> Cmm.writeRaw f (module_ r) (reverse (raw r))

-- | Called when the back end is done with a module. The command gets the files of the one before, because this one's object file is
-- written only now.
handOver :: Tap -> IO ()
handOver tap = do
  finish tap
  readIORef (written tap) >>= writeIORef (waiting tap) . reverse
  writeIORef (written tap) []

-- | Gives the files that wait to the command that wants them.
finish :: Tap -> IO ()
finish tap = do
  files <- readIORef (waiting tap)
  writeIORef (waiting tap) []
  case (each tap, files) of
    (program : args, fs@(_ : _)) -> do
      hFlush stdout
      (code, out, err) <- readProcessWithExitCode program (args ++ fs) ""
      putStr (out ++ err)
      -- 1 says that something differs, which the output tells better.
      when (code `notElem` [ExitSuccess, ExitFailure 1]) $ putStrLn (unwords fs ++ ": " ++ show code)
      mapM_ removeFile fs
    _ -> pure ()
