{-# LANGUAGE CPP #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE RankNTypes #-}
-- | A GHC that compiles modules one at a time, of any unit it's told of, as @ghc -c@ would. It keeps what it reads from
-- interfaces, so a module costs only its own work. fhc runs several of these side by side and says which one compiles what.
--
-- Usage: @compile LIBDIR@
--
-- Requests are lines of fields separated by tabs:
--
-- * @u KEY DIR ARGUMENTS PATH UNIT...@: there is a unit, called KEY from now on. GHC works in the directory DIR, with the arguments
--   in the file ARGUMENTS, one per line, and finds programs with PATH. Each file UNIT describes one of the libraries it can see that
--   aren't in GHC's own database.
-- * @c KEY SOURCE@: compile a source file.
-- * @l KEY SOURCE@: the same for a module that is in a loop of imports, or that imports one.
-- * @C@ and @L@ instead of @c@ and @l@: GHC generates the code itself, whatever @FHC_CODE@ says.
--
-- The answers to these are lines that start with a letter and a tab:
--
-- * @i HASH@: the interface is there, and HASH is its ABI hash.
-- * @p COUNT OBJECT@: fhc has to make the object file OBJECT, from the program that is in the file @FHC_CODE@ (see "Program"). COUNT
--   is how many unique numbers GHC has given out. Without that variable, GHC makes the object files.
-- * @e TEXT@: a line of an error message.
-- * @m FILES@: memory ran out. The process ends after that.
-- * @k@: done. @f@: failed.
--
-- What Template Haskell code prints goes to standard error.
module Main (main) where

import Control.Concurrent.MVar (newMVar)
import Control.Exception
import Control.Monad
import Control.Monad.IO.Class
import Data.IORef
import Data.List (isSuffixOf)
import qualified Data.Map.Strict as Map
import Data.Maybe (isJust)
import qualified Data.Set as Set
import Data.Word (Word64)
import System.Directory
import System.Environment (getArgs, lookupEnv, setEnv)
import System.Exit (ExitCode (..))
import System.FilePath ((</>))
import System.IO
import System.Posix.IO (dup, dupTo, fdToHandle, stdError, stdOutput)
import System.Posix.Process (exitImmediately)

import GHC
import qualified GHC.Data.EnumSet as EnumSet
import qualified GHC.Data.ShortText as ST
import GHC.Data.FastString (mkFastString)
import GHC.Driver.Config.Diagnostic
import GHC.Driver.Env
import GHC.Driver.Errors (printMessages)
import GHC.Driver.Hooks
import GHC.Driver.Main (hscGenHardCode, hscMaybeWriteIface)
import GHC.Driver.Monad (reflectGhc, reifyGhc)
import GHC.Driver.Phases (Phase (As, StopLn), StopPhase (..))
import GHC.Driver.Pipeline (compileFile, compileForeign)
import GHC.Driver.Pipeline.Execute (compileStub, phaseOutputFilenameNew, runPhase)
import GHC.Driver.Pipeline.Phases
import GHC.Driver.Session
#if __GLASGOW_HASKELL__ >= 908
import GHC.Iface.Load (loadUserInterface)
#endif
import GHC.Iface.Make (mkFullIface)
import GHC.Linker.Types (uninitializedLoader)
import GHC.Runtime.Interpreter (Interp (..), InterpInstance (..))
import GHC.Settings (ToolSettings (..))
#if __GLASGOW_HASKELL__ >= 908
import GHC.Tc.Utils.Monad (initIfaceLoad)
#endif
#if __GLASGOW_HASKELL__ >= 912
import GHC.Types.ForeignStubs (ForeignStubs (NoStubs))
#endif
import GHC.Types.SourceError
#if __GLASGOW_HASKELL__ >= 908
import GHC.Types.SourceFile (HscSource (HsSrcFile))
import GHC.Types.Unique.FM (emptyUFM)
#endif
import GHC.Unit
import GHC.Unit.Env
import GHC.Unit.External (ExternalPackageState (..), ExternalUnitCache (..), initExternalUnitCache)
import GHC.Unit.Finder (flushFinderCaches, initFinderCache)
import GHC.Unit.Home.ModInfo (emptyHomeModInfoLinkable)
#if __GLASGOW_HASKELL__ >= 914
import GHC.Data.FastString.Env (emptyFsEnv)
import GHC.Data.OsPath (unsafeEncodeUtf)
import GHC.Runtime.Interpreter.Types.SymbolCache (mkInterpSymbolCache)
import GHC.Unit.External.Index (UnitIndexCache, cacheExternalUnitDatabase)
import GHC.Unit.Home.Graph (unitEnv_singleton)
import GHC.Unit.Home.PackageTable (emptyHomePackageTable)
#else
import GHC.Unit.Home.ModInfo (emptyHomePackageTable)
#endif
import GHC.Unit.Module.ModGuts (CgGuts)
#if __GLASGOW_HASKELL__ >= 914
import GHC.Unit.Module.ModIface (mi_mod_hash)
#else
import GHC.Unit.Module.ModIface (ModIfaceBackend (..))
#endif
import GHC.Unit.Module.Status (HscBackendAction (..))
import qualified GHC.Unit.State as State
import GHC.Utils.Logger
import GHC.Utils.Outputable
import GHC.Utils.TmpFs (cleanCurrentModuleTempFiles)
import GHC.Types.Error

import Families
import Program

main :: IO ()
main = do
  libdir : _ <- getArgs
  -- Nothing but answers may go where they go.
  answers <- dup stdOutput >>= fdToHandle
  _ <- dupTo stdError stdOutput
  mapM_ (`hSetEncoding` utf8) [answers, stdin]
  hSetBuffering answers LineBuffering
  let say = hPutStrLn answers
  defaultErrorHandler defaultFatalMessager defaultFlushOut $ runGhc (Just libdir) $ do
    base <- openBase say
    let serve units = do
          asked <- liftIO (try getLine :: IO (Either IOException String))
          case fmap fields asked of
            Right ("u" : key : dir : arguments : path : others) -> serve (Map.insert key (Told dir path arguments others) units)
            Right [verb, key, source] | Just unit <- Map.lookup key units -> do
              done <- tryGhc $ do
                open <- openUnit base unit
                liftIO (writeIORef (whose base) (verb `elem` ["C", "L"]))
                liftIO (writeIORef (loops base) (verb `elem` ["l", "L"]))
                liftIO (compile base open source)
                pure open
              liftIO (either (explain say base) (const (say "k\t")) done)
              serve (either (const id) (Map.insert key) done units)
            _ -> pure ()
    serve Map.empty
  exitImmediately ExitSuccess
  where
    fields l = case break (== '\t') l of
      (f, _ : rest) -> f : fields rest
      (f, []) -> [f]

tryGhc :: Ghc a -> Ghc (Either SomeException a)
tryGhc act = reifyGhc $ \s -> try (reflectGhc act s)

-- | Tells why something failed.
explain :: (String -> IO ()) -> Base -> SomeException -> IO ()
explain say base e = do
  case fromException e of
    Just (SourceError msgs) -> printMessages (hsc_logger env) (initPrintConfig flags) (initDiagOpts flags) msgs
    Nothing -> mapM_ (say . ("e\t" ++)) (lines (displayException e))
  case fromException e of
    -- A process that used up its memory gives most of it back only when it ends.
    Just HeapOverflow -> say "m\t" >> exitImmediately (ExitFailure 1)
    _ -> say "f\t"
  where
    env = start base
    flags = hsc_dflags env

-- | What all units share.
data Base = Base
  { start :: HscEnv
  , own :: Databases
    -- ^ GHC's own database.
  , plain, exposing, optimizing :: ExternalUnitCache
    -- ^ What was read from interfaces, of all units: for modules that are compiled without optimization, for those of them that nevertheless
    -- tell others of their functions' code, and for optimized ones. GHC leaves out more for the first two. With only one of these, what comes
    -- out would depend on what was compiled before.
  , families :: Families
    -- ^ Type families that GHC reduces faster (see "Families"), for the first kind of modules. The proofs may not get into an interface.
  , described :: IORef (Map.Map FilePath UnitInfo)
  , whose :: IORef Bool
    -- ^ Whether GHC has to generate the code of the current module itself.
  , loops :: IORef Bool
    -- ^ Whether the current module is in a loop of imports, or imports one that is.
  , handOver :: Maybe Way
  , unoptimized :: Bool
    -- ^ Whether what modules say about optimization doesn't count.
  }

-- | Where the packages of GHC itself are described: the databases as they were read, or what GHC 9.14 remembers them in.
#if __GLASGOW_HASKELL__ >= 914
type Databases = UnitIndexCache
#else
type Databases = [State.UnitDatabase UnitId]
#endif

-- | How a module's program gets to fhc, if fhc can generate its code. Then the result is what fhc has to know besides the program.
type Way = HscEnv -> CgGuts -> ModLocation -> Maybe (IO Word64)

openBase :: (String -> IO ()) -> Ghc Base
openBase say = do
  first <- getSessionDynFlags
  logger <- getLogger
  (flags, _, _) <- parseDynamicFlags logger first (map (mkGeneralLocated "fhc") ["-dynamic", "-no-user-package-db", "-hide-all-packages"])
  fhc <- liftIO (lookupEnv "FHC_PROGRAM")
  let mine = maybe id callFhc fhc flags {ghcMode = OneShot, ghcLink = NoLink, backend = ncgBackend, verbosity = 0}
  setTopSessionDynFlags mine
  pushLogHookM (const (logTo say))
#if __GLASGOW_HASKELL__ >= 914
  databases <- hscUIC <$> getSession
#else
  (databases, _, _, _) <- liftIO (State.initUnits logger mine Nothing Set.empty)
#endif
  way <- liftIO (lookupEnv "FHC_CODE" >>= maybe (pure Nothing) (programTo mine))
  simple <- liftIO (isJust <$> lookupEnv "FHC_PLAIN")
  let cache = liftIO initExternalUnitCache
  base <- Base <$> getSession <*> pure databases <*> cache <*> cache <*> cache <*> liftIO newFamilies <*> liftIO (newIORef Map.empty) <*> liftIO (newIORef False)
    <*> liftIO (newIORef False) <*> pure way <*> pure simple
  pure base {start = (start base) {hsc_hooks = hooks say base}}

#if __GLASGOW_HASKELL__ != 908
type Families = IORef ()

newFamilies :: IO Families
newFamilies = newIORef ()

withFamilies :: Families -> Bool -> HscEnv -> HscEnv
withFamilies _ _ env = env
#endif

-- | Programs go into this file. The flags are those of a session without a unit.
programTo :: DynFlags -> FilePath -> IO (Maybe Way)
#if __GLASGOW_HASKELL__ == 908
programTo usual file = do
  files <- newFiles
  pure (Just (\env guts place -> if isPlain usual (hsc_dflags env) guts then Just (compileTo files file env guts place) else Nothing))
#else
programTo _ _ = pure Nothing
#endif

-- | GHC's messages as answers.
logTo :: (String -> IO ()) -> LogAction
logTo say flags cls loc msg = case cls of
  MCDiagnostic SevError _ _ -> tell (mkLocMessage cls loc msg)
  MCDiagnostic {} -> pure ()
  MCFatal -> tell msg
  _ -> pure ()
  where
    tell :: SDoc -> IO ()
    tell doc = mapM_ (say . ("e\t" ++)) (lines (renderWithContext (log_default_user_context flags) doc))

-- | Have fhc stand in for the C compiler where GHC links, asks where a library is, or preprocesses a
-- module with CPP. Its answer takes a tenth of the time.
callFhc :: FilePath -> DynFlags -> DynFlags
callFhc fhc flags =
  flags
    { toolSettings =
        tools
          { toolSettings_pgm_l = instead "--link" (toolSettings_pgm_l tools)
          , toolSettings_pgm_P = instead "--cpp" (toolSettings_pgm_P tools)
          }
    }
  where
    tools = toolSettings flags
    instead word (compiler, options) = (fhc, Option word : Option compiler : options)

-- | A unit as fhc told of it: its directory, where its programs are, the file with its arguments, and those that describe other units. Or
-- a session for it.
data Unit' = Told FilePath String FilePath [FilePath] | Open FilePath String HscEnv

-- | Starts a session for a unit unless it has one. It shares what was read from interfaces with the others, but not where
-- modules are or what the interpreter loaded: that would be bound to the code of units it doesn't belong to.
openUnit :: Base -> Unit' -> Ghc Unit'
openUnit _ open@Open {} = pure open
openUnit base (Told dir path arguments others) = do
  let env = start base
      logger = hsc_logger env
  liftIO (setCurrentDirectory dir)
  args <- liftIO (lines <$> readFile arguments)
  (said, _, _) <- parseDynamicFlags logger (hsc_dflags env) (map (mkGeneralLocated arguments) args)
  -- Parts of an interface are read when they are needed. By then GHC may work in another unit's directory.
  let flags = said {hiDir = fmap (dir </>) (hiDir said)}
  infos <- liftIO (mapM (describe base) others)
#if __GLASGOW_HASKELL__ >= 914
  -- GHC takes a database that it remembers for the one in the file of that name. The arguments name others, for whoever has nothing else to go by.
  let name = unsafeEncodeUtf ("/fhc/" ++ unitIdString (homeUnitId_ flags))
  liftIO (cacheExternalUnitDatabase (own base) (State.UnitDatabase name infos))
  (state, home, constants) <- liftIO (State.initUnits logger flags {packageDBFlags = PackageDB (PkgDbPath name) : packageDBFlags (hsc_dflags env)} (own base) Set.empty)
  nothing <- liftIO emptyHomePackageTable
#else
  (databases, state, home, constants) <- liftIO (State.initUnits logger flags (Just (own base ++ [State.UnitDatabase "fhc" infos])) Set.empty)
  let nothing = emptyHomePackageTable
#endif
  mine <- liftIO (updatePlatformConstants flags constants)
  let unit = homeUnitId_ mine
      graph = unitEnv_singleton unit HomeUnitEnv
        { homeUnitEnv_units = state
#if __GLASGOW_HASKELL__ < 914
        , homeUnitEnv_unit_dbs = Just databases
#endif
        , homeUnitEnv_dflags = mine
        , homeUnitEnv_hpt = nothing
        , homeUnitEnv_home_unit = Just home
        }
  units <- liftIO (initUnitEnv unit graph (ghcNameVersion mine) (targetPlatform mine))
  finder <- liftIO initFinderCache
  loader <- liftIO uninitializedLoader
#if __GLASGOW_HASKELL__ >= 914
  interpreter <- Interp InternalInterp loader <$> liftIO mkInterpSymbolCache <*> liftIO (newMVar emptyFsEnv)
#elif __GLASGOW_HASKELL__ >= 908
  interpreter <- Interp InternalInterp loader <$> liftIO (newMVar emptyUFM)
#else
  let interpreter = Interp InternalInterp loader
#endif
  pure . Open dir path $ hscSetFlags mine env
    { hsc_unit_env = units {ue_eps = plain base}
    , hsc_FC = finder
    , hsc_interp = Just interpreter
    }

-- | Reads the description of a library. fhc writes these; see @src/packages/describe.blood@.
describe :: Base -> FilePath -> IO UnitInfo
describe base file = do
  known <- readIORef (described base)
  case Map.lookup file known of
    Just info -> pure info
    Nothing -> do
      text' <- readFile file
      info <- evaluate (parse (map (splitOn '\t') (lines text')))
      modifyIORef' (described base) (Map.insert file info)
      pure info
  where
    parse = \case
      [ [unit, package, version, library], depends, imports, libraries, system, interpreter, places, shared, frameworks', frameworkDirs, linking
        , compiling, headers, headerDirs, exposed, hidden ] -> GenericUnitInfo
          { unitId = stringToUnitId unit
          , unitInstanceOf = stringToUnitId unit
          , unitInstantiations = []
          , unitPackageId = PackageId (mkFastString (package ++ "-" ++ version))
          , unitPackageName = PackageName (mkFastString package)
          , unitPackageVersion = Version (map read (splitOn '.' version)) []
          , unitComponentName = if null library then Nothing else Just (PackageName (mkFastString library))
          , unitAbiHash = ST.pack ""
          , unitDepends = map stringToUnitId (list depends)
          , unitAbiDepends = []
          , unitImportDirs = texts imports
          , unitLibraries = texts libraries
          , unitExtDepLibsSys = texts system
          , unitExtDepLibsGhc = texts interpreter
          , unitLibraryDirs = texts places
          , unitLibraryDynDirs = texts (if null (list shared) then places else shared)
          , unitExtDepFrameworks = texts frameworks'
          , unitExtDepFrameworkDirs = texts frameworkDirs
          , unitLinkerOptions = texts linking
          , unitCcOptions = texts compiling
          , unitIncludes = texts headers
          , unitIncludeDirs = texts headerDirs
          , unitHaddockInterfaces = []
          , unitHaddockHTMLs = []
          , unitExposedModules = map export (list exposed)
          , unitHiddenModules = map mkModuleName (list hidden)
          , unitIsIndefinite = False
          , unitIsExposed = True
          , unitIsTrusted = False
          }
      _ -> error (file ++ " isn't the description of a library")
    list = filter (not . null)
    texts = map ST.pack . list
    -- @NAME@, or @NAME UNIT ORIGINAL@ for a module of another unit.
    export e = case splitOn ' ' e of
      [name, unit, original] -> (mkModuleName name, Just (mkModule (RealUnit (Definite (stringToUnitId unit))) (mkModuleName original)))
      _ -> (mkModuleName e, Nothing)

splitOn :: Char -> String -> [String]
splitOn c s = case break (== c) s of
  (a, _ : rest) -> a : splitOn c rest
  (a, []) -> [a]

-- | Compiles a source file. If the module is in a loop of imports, an hs-boot file's interface may have been read afterwards,
-- and GHC would never put the module's own in its place, so all that was read is forgotten.
compile :: Base -> Unit' -> FilePath -> IO ()
compile base unit source = case unit of
  Told {} -> pure ()
  Open dir path env -> do
    setCurrentDirectory dir
    -- Preprocessors and splices start programs.
    setEnv "PATH" path
    before <- mapM readIORef known
    quick <- readIORef (families base)
    loop <- readIORef (loops base)
    void (compileFile env NoStop (source, Nothing)) `finally` do
      when loop (zipWithM_ writeIORef known before >> writeIORef (families base) quick)
      -- GHC notes where the interface of an hs-boot file is in the place of the module's own.
      when ("-boot" `isSuffixOf` source) (flushFinderCaches (hsc_FC env) (hsc_unit_env env))
      cleanCurrentModuleTempFiles (hsc_logger env) (hsc_tmpfs env)
  where known = map euc_eps [plain base, exposing base, optimizing base]

-- | To know what an import is, GHC 9.8 and later read interfaces without the care that they take elsewhere (@lookupGREInfo@). If a module
-- imports its own names from another one, which has them from its hs-boot file, they take the instances of that file for those of another
-- module, and find them twice. So its interface is read before anything asks for it, and its instances are left out.
withoutOwnInstances :: HscEnv -> ModSummary -> IO ()
#if __GLASGOW_HASKELL__ >= 908
withoutOwnInstances env summary = do
  written <- doesFileExist (ml_hi_file (ms_location summary) ++ "-boot")
  when (written && ms_hsc_src summary == HsSrcFile) $ do
    let cache = euc_eps (ue_eps (hsc_unit_env env))
    before <- readIORef cache
    _ <- initIfaceLoad env (loadUserInterface IsBoot (text "the module itself has its instances") (ms_mod summary))
    modifyIORef' cache (\eps -> eps {eps_inst_env = eps_inst_env before})
#else
withoutOwnInstances _ _ = pure ()
#endif

-- | What differs from what GHC does by itself: the interface is written before the code is generated, fhc generates the code if it
-- can, the interpreter loads only the libraries that a splice needs, not all the unit can see, and a module may not ask for optimization.
hooks :: (String -> IO ()) -> Base -> Hooks
hooks say base = emptyHooks {runPhaseHook = Just (PhaseHook phase)}
  where
    phase :: TPhase a -> IO a
    phase = \case
      T_FileArgs env file | unoptimized base -> (\(flags, warnings, more) -> (keepPlain flags, warnings, more)) <$> runPhase (T_FileArgs env file)
      T_Hsc env summary -> do
        env' <- knowing env
        loop <- readIORef (loops base)
        when loop (withoutOwnInstances env' summary)
        runPhase (T_Hsc (withoutPreload env') summary)
      T_HscPostTc env summary checked warnings hash -> knowing env >>= \env' -> runPhase (T_HscPostTc env' summary checked warnings hash)
      T_HscBackend pipe env name source place made -> knowing env >>= \env' -> backend' (T_HscBackend pipe env' name source place made)
      T_As _ pipe env place file | file == noAssembly -> phaseOutputFilenameNew StopLn pipe env place
      this -> runPhase this
    backend' :: TPhase a -> IO a
    backend' = \case
      T_HscBackend pipe env _ _ place made@HscRecomp {} | gopt Opt_OmitInterfacePragmas (hsc_dflags env) -> do
        -- Without optimization the interface doesn't depend on the code.
#if __GLASGOW_HASKELL__ >= 912
        interface <- mkFullIface env (hscs_partial_iface made) Nothing Nothing NoStubs []
#else
        interface <- mkFullIface env (hscs_partial_iface made) Nothing Nothing
#endif
        hscMaybeWriteIface (hsc_logger env) (hsc_dflags env) False interface (hscs_old_iface_hash made) (hscs_mod_location made)
        tell interface
        self <- readIORef (whose base)
        case handOver base of
          Just way | not self, Just write <- way env (hscs_guts made) (hscs_mod_location made) -> do
            count <- write
            object <- phaseOutputFilenameNew StopLn pipe env (Just place)
            say ("p\t" ++ show count ++ "\t" ++ object)
            pure ([], interface, emptyHomeModInfoLinkable, noAssembly)
          _ -> do
            wanted <- phaseOutputFilenameNew (As False) pipe env (Just place)
            (assembly, stub, foreigns, _, _) <- hscGenHardCode env (hscs_guts made) (hscs_mod_location made) wanted
            stubs <- mapM (compileStub env) stub
            others <- mapM (uncurry (compileForeign env)) foreigns
            pure (maybe id (:) stubs others, interface, emptyHomeModInfoLinkable, assembly)
      this@T_HscBackend {} -> do
        made@(_, interface, _, _) <- runPhase this
        tell interface
        pure made
      this -> runPhase this
    -- The module's own options are known by now.
    knowing :: HscEnv -> IO HscEnv
    knowing env
      | not (gopt Opt_IgnoreInterfacePragmas (hsc_dflags env)) = pure (reading optimizing)
      | gopt Opt_OmitInterfacePragmas (hsc_dflags env) = (\loop -> withFamilies (families base) loop (reading plain)) <$> readIORef (loops base)
      | otherwise = pure (reading exposing)
      where reading cache = env {hsc_unit_env = (hsc_unit_env env) {ue_eps = cache base}}
    -- What takes the place of the assembly's file when fhc makes the object file.
    noAssembly = ""
    tell :: ModIface -> IO ()
#if __GLASGOW_HASKELL__ >= 914
    tell interface = say ("i\t" ++ show (mi_mod_hash interface))
#else
    tell interface = say ("i\t" ++ show (mi_mod_hash (mi_final_exts interface)))
#endif

-- | The options of a module without optimization and files for editors, as @Flags.keep_plain@ in @src/exact/flags/flags.blood@ has them.
keepPlain :: DynFlags -> DynFlags
keepPlain flags = (if optimizes then plain else flags) `gopt_unset` Opt_WriteHie
  where
    plain = updOptLevel 0 flags
    -- Whether -O0 would take something back. GHC 9.6 doesn't export its table of levels.
    optimizes = not (all (`EnumSet.member` generalFlags plain) (EnumSet.toList (generalFlags flags)))

withoutPreload :: HscEnv -> HscEnv
withoutPreload env = env {hsc_unit_env = units {ue_home_unit_graph = fmap without (ue_home_unit_graph units)}}
  where
    units = hsc_unit_env env
    without u = u {homeUnitEnv_units = (homeUnitEnv_units u) {State.preloadUnits = []}}
