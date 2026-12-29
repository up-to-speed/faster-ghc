{-# LANGUAGE CPP #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE InterruptibleFFI #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE RankNTypes #-}
-- | A GHC that stays alive between builds. It holds every local component of a project as a home
-- unit in one session, so package interfaces are read once and a rebuild costs only the modules
-- that changed.
--
-- Usage: @server SOCKET LIBDIR ROOT JOBS IDLE (DIR UNIT.args)...@
--
-- * SOCKET: the Unix socket to listen on.
-- * LIBDIR: GHC's library directory.
-- * ROOT: the project's directory. Messages name files relative to it.
-- * JOBS: how many modules to compile at once.
-- * IDLE: seconds without a request after which the server exits.
-- * DIR: the directory a component's Template Haskell code runs in, where cabal would run GHC.
-- * UNIT.args: one file per component, holding GHC flags and the modules to build, one per line.
--
-- A request is one line of fields separated by tabs: a verb, options separated by commas, and
-- what to compile, with all it needs: units (@id@) or modules (@id:Name@); none means everything.
-- The verbs are @build@, @check@ (types only, no code) and @quit@. The options are @force@ (compile
-- even what is up to date) and @splices@ (there may be Template Haskell, so get its libraries
-- ready). A client that hangs up stops its request.
--
-- The reply is GHC's output as text. Lines starting with a control character are for fhc:
--
-- > \SOHe...                       the rest of the line belongs on standard error
-- > \SOHm unit module file object  a module that is now up to date (fields separated by tabs)
-- > \SOHf unit file                a file the unit's modules read, besides their own sources
-- > \SOHo file...                  memory ran out while these sources were being compiled
-- > \STXok                         the build succeeded (last line)
-- > \STXfailed                     the build failed (last line)
module Main (main) where

import Control.Concurrent
import Control.Exception
import Control.Monad
import qualified Control.Monad.Catch as MC
import Control.Monad.IO.Class
import qualified Data.ByteString as Bytes
import qualified Data.ByteString.Char8 as Chars
import Data.ByteString.Internal (fromForeignPtr)
import qualified Data.ByteString.Lazy as Text
import Data.IORef
import Data.List (delete, intercalate, isInfixOf, isPrefixOf, isSuffixOf, partition, sortOn)
import Data.Maybe (catMaybes, isJust, isNothing, mapMaybe, maybeToList)
import qualified Data.Map.Lazy as Lazy (insert)
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import Data.Time.Clock (UTCTime, getCurrentTime)
import Foreign
import Foreign.C
import qualified GHC.Foreign as Encoded (withCStringLen)
import GHC.IO.Encoding (getFileSystemEncoding)
import System.Directory
import System.FilePath (makeRelative, takeDirectory, (</>))
import System.Environment (getArgs, lookupEnv)
import System.Exit (ExitCode (..))
import System.IO
import System.IO.Unsafe (unsafePerformIO)
import System.Mem (performMajorGC)
import System.Posix.DynamicLinker (DL, RTLDFlags (..), dlopen)
import System.Posix.IO (closeFd, dup, dupTo, fdToHandle, stdError, stdOutput)
import System.Posix.Process (exitImmediately)
import System.Posix.Types (Fd (..))
import System.Timeout (timeout)

import GHC.Conc (TVar, atomically, newTVarIO, readTVar, retry, writeTVar)

import GHC
import GHC.Driver.Env
#if __GLASGOW_HASKELL__ >= 908
import GHC.Driver.Errors (printMessages, printOrThrowDiagnostics)
#else
import GHC.Driver.Errors (handleFlagWarnings, printMessages)
#endif
import GHC.Driver.Errors.Types
import GHC.Driver.Config.CmmToAsm (initNCGConfig)
import GHC.Driver.Config.Diagnostic
import GHC.Driver.Config.Logger (initLogFlags)
import GHC.Driver.Backend (DefunctionalizedPostHscPipeline (..), backendPostHscPipeline)
import GHC.Driver.Monad (modifyLogger, modifySession, reflectGhc, reifyGhc)
import GHC.Data.FastString (mkFastString, mkFastStringByteString, unpackFS)
import qualified GHC.Data.StringBuffer as Buffer
import qualified GHC.Data.Stream as Stream
import GHC.Driver.Hooks
import GHC.Driver.Main (Messager, hscCompileCoreExpr', hscGenHardCode, hscMaybeWriteIface)
import GHC.Driver.Make
import GHC.Driver.Phases (Phase (As), isHaskellishTarget)
import GHC.Driver.Pipeline (compileForeign)
import GHC.Driver.Pipeline.Execute (compileStub, phaseOutputFilenameNew, runPhase)
import GHC.Driver.Pipeline.Monad (PipeEnv)
import GHC.Driver.Pipeline.Phases
import GHC.Driver.Session
import GHC.Cmm (CmmGroupSRTs, GenCmmDecl (..), RawCmmGroup)
import GHC.Cmm.Info (cmmToRawCmm)
import GHC.Cmm.Utils (toBlockList)
import GHC.CmmToAsm (nativeCodeGen)
import GHC.Core.FVs (exprSomeFreeVarsList)
import GHC.Iface.Load (loadInterface)
import GHC.Iface.Make (mkFullIface)
import GHC.Linker.Loader (LoaderState (..), getLoaderState, unload)
import GHC.Linker.Types (linkableTime)
import GHC.Tc.Gen.Splice (defaultRunMeta)
import GHC.Tc.Types (FrontendResult (..), TcGblEnv (..))
import GHC.Tc.Utils.Monad (initIfaceCheck, updTopEnv)
import GHC.Types.Name (nameModule_maybe)
import GHC.Types.Var (varName)
import GHC.Platform (platformHsSOName)
import GHC.Unit (GenWithIsBoot (..), UnitId, moduleUnitId, stringToUnit, unitIdString, unitString)
import GHC.Unit.Env
import GHC.Unit.Finder (initFinderCache)
import GHC.Unit.Finder.Types (FinderCache (..))
#if __GLASGOW_HASKELL__ >= 912
import GHC.StgToCmm.CgUtils (CgStream)
import GHC.Types.ForeignStubs (ForeignStubs (NoStubs))
import GHC.Types.Unique.DSM (initDUniqSupply, runUDSMT)
#else
import GHC.Data.Stream (Stream)
import GHC.Types.Unique.Supply (mkSplitUniqSupply)
#endif
import GHC.Unit.Home.ModInfo (HomeModInfo (..), HomeModLinkable, emptyHomeModInfoLinkable, homeModInfoByteCode, homeModInfoObject)
#if __GLASGOW_HASKELL__ >= 914
import GHC.Unit.Home.Graph (UnitEnvGraph (..), unitEnv_keys, unitEnv_lookup, unitEnv_lookup_maybe, unitEnv_new)
import GHC.Unit.Home.PackageTable (emptyHomePackageTable, lookupHpt)
#else
import GHC.Unit.Home.ModInfo (emptyHomePackageTable, lookupHpt)
#endif
import GHC.Unit.Info (collectLibraryDirs, unitHsLibs)
import GHC.Unit.Module.Deps (Usage (..))
#if __GLASGOW_HASKELL__ >= 914
import GHC.Types.Unique.Set (emptyUniqSet)
import GHC.Unit.Module.ModIface (IfaceSelfRecomp (..), mi_usages, set_mi_self_recomp)
#elif __GLASGOW_HASKELL__ >= 912
import GHC.Unit.Module.ModIface (set_mi_usages)
#endif
import GHC.Unit.External (eps_PIT, eucEPS)
import GHC.Unit.Module.Env (lookupModuleEnv, moduleEnvKeys)
#if __GLASGOW_HASKELL__ >= 914
import GHC.Unit.Module.Graph (ModuleGraphNode (..), ModuleNodeInfo (..), NodeKey (..), mgModSummaries', mgReachable)
#else
import GHC.Unit.Module.Graph (ModuleGraphNode (..), NodeKey (..), mgModSummaries', mgTransDeps)
#endif
import GHC.Unit.Module.ModGuts (CgGuts (..))
import GHC.Unit.Module.ModSummary (isBootSummary, msHsFilePath, ms_unitid)
import GHC.Unit.Module.Status (HscBackendAction (..))
import qualified GHC.Unit.State as State
import GHC.Fingerprint (Fingerprint, fingerprint0, getFileHash)
import GHC.Settings (ToolSettings (..))
#if __GLASGOW_HASKELL__ >= 908
import GHC.Iface.Load (WhereFrom (..))
#else
import GHC.Tc.Types (WhereFrom (..))
#endif
import GHC.Iface.Recomp (CompileReason (..), RecompileRequired (..))
import GHC.Types.SourceError
import GHC.Types.SrcLoc
import GHC.Types.Error
import GHC.Utils.Error (logInfo)
import GHC.Utils.Logger
import GHC.Utils.Outputable
import GHC.Utils.TmpFs (TempFileLifetime (..), cleanCurrentModuleTempFiles, forkTmpFsFrom, newTempName)


-- ---------------------------------------------------------------------------------------------
-- Sockets, by hand: GHC's own packages have no socket library.

foreign import ccall unsafe "socket" c_socket :: CInt -> CInt -> CInt -> IO CInt
foreign import ccall unsafe "bind" c_bind :: CInt -> Ptr () -> CUInt -> IO CInt
foreign import ccall unsafe "listen" c_listen :: CInt -> CInt -> IO CInt
foreign import ccall interruptible "accept" c_accept :: CInt -> Ptr () -> Ptr () -> IO CInt

-- The address that `bind` takes has room for the 103 bytes of a path that fhc allows and a zero.
listenOn :: FilePath -> IO CInt
listenOn path = do
  encoding <- getFileSystemEncoding
  Encoded.withCStringLen encoding path $ \(name, size) -> allocaBytes 110 $ \p -> do
    when (size > 103) $ ioError (userError ("too long for a socket: " ++ path))
    fd <- throwErrnoIfMinus1 "socket" (c_socket 1 1 0)
    fillBytes p 0 110
#if defined(darwin_HOST_OS)
    pokeByteOff p 0 (fromIntegral (2 + size + 1) :: Word8)
    pokeByteOff p 1 (1 :: Word8)
#else
    pokeByteOff p 0 (1 :: Word16)
#endif
    copyBytes (p `plusPtr` 2) name size
    _ <- throwErrnoIfMinus1 "bind" (c_bind fd p (fromIntegral (2 + size + 1)))
    _ <- throwErrnoIfMinus1 "listen" (c_listen fd 16)
    pure fd

-- ---------------------------------------------------------------------------------------------

main :: IO ()
main = do
  socket : libdir : root : jobs : idle : rest <- getArgs
  -- Bind before loading anything, so that a client can connect at once and wait.
  _ <- try (removeFile socket) :: IO (Either IOException ())
  listener <- listenOn socket
  out <- newIORef stderr
  let readBefore = socket ++ ".interfaces"
      quit = removeFile socket `catch` (\e -> const (pure ()) (e :: IOException))
      connection seconds = timeout (seconds * 1000000) $
        throwErrnoIfMinus1Retry "accept" (c_accept listener nullPtr nullPtr)
  flip finally quit $ defaultErrorHandler defaultFatalMessager defaultFlushOut $
    runGhc (Just libdir) $ do
      names <- liftIO (newIORef Map.empty)
      pushLogHookM (const (logTo root names out))
      modifyLogger (pushDumpHook (dumpInPlace (map fst (pairs rest))))
      ready <- tryGhc $ do
        (targets, dirs) <- openUnits (takeDirectory socket) (read jobs) (pairs rest)
        work <- newWork dirs
        modifySession $ \env -> env {hsc_hooks = hooks work}
        getSession >>= \env -> liftIO (readAhead env readBefore)
        building <- liftIO . newSide names work =<< getSession
        checking <- liftIO . newSide names work =<< liftIO . withoutCode =<< getSession
        pure (targets, building, checking)
      let serve = do
            soon <- liftIO (connection 2)
            next <- case soon of
              Just fd -> pure (Just fd)
              -- Nobody is waiting: a good time to tidy up, which also gives memory back.
              Nothing -> do
                getSession >>= \env -> liftIO (noteRead env readBefore)
                liftIO (replicateM_ 4 performMajorGC >> connection (read idle))
            forM_ next $ \fd -> do
              h <- liftIO (fdToHandle (Fd fd))
              liftIO (hSetBuffering h LineBuffering >> hSetEncoding h utf8)
              liftIO (writeIORef out h)
              asked <- liftIO (try (hGetLine h) :: IO (Either IOException String))
              more <- case fmap fields asked of
                Right ("quit" : _) -> pure False
                Right (verb : options : wanted) -> do
                  (ok, more) <- case ready of
                    Left e -> liftIO (sayErr h (displayException e)) >> pure (False, True)
                    Right (targets, building, checking) -> do
                      let side = if verb == "check" then checking else building
                          how = How
                            { force = "force" `isInfixOf` options
                            , splices = "splices" `isInfixOf` options
                            , tell = say h
                            }
                      r <- tryGhc . whileHeard h . outputTo (Fd fd) $ request side root how targets wanted
                      -- A process that used up its memory gives most of it back only when it ends.
                      pure (either (const False) id r, either ((/= Just HeapOverflow) . fromException) (const True) r)
                  liftIO (say h (if ok then "\STXok" else "\STXfailed"))
                  pure more
                _ -> pure True
              liftIO (writeIORef out stderr)
              liftIO (ignoringIO (hClose h))
              when more serve
      serve
  -- The runtime system would look through all its memory once more.
  exitImmediately ExitSuccess
  where
    fields l = case break (== '\t') l of
      (f, _ : rest) -> f : fields rest
      (f, []) -> [f]
    pairs = \case
      a : b : rest -> (a, b) : pairs rest
      _ -> []

-- | Stop when the client hangs up. It sends nothing after its request, so a read that returns
-- means it is gone.
whileHeard :: Handle -> Ghc a -> Ghc a
whileHeard h act = reifyGhc $ \s -> do
  me <- myThreadId
  let listen = do
        r <- try (hGetLine h) :: IO (Either IOException String)
        either (const (throwTo me UserInterrupt)) (const listen) r
  bracket (forkIO listen) killThread (\_ -> reflectGhc act s)

tryGhc :: Ghc a -> Ghc (Either SomeException a)
tryGhc act = reifyGhc $ \s -> try (reflectGhc act s)

ignoringIO :: IO () -> IO ()
ignoringIO act = act `catch` \e -> const (pure ()) (e :: IOException)

say :: Handle -> String -> IO ()
say h s = ignoringIO (hPutStrLn h s >> hFlush h)

sayErr :: Handle -> String -> IO ()
sayErr h s = forM_ (lines s) $ \l -> say h ("\SOHe" ++ l)

-- | GHC's messages, sent to whoever is asking. Diagnostics carry the standard error mark.
logTo :: FilePath -> IORef (Map.Map FilePath FilePath) -> IORef Handle -> LogAction
logTo root files ref flags cls loc msg = do
  h <- readIORef ref
  known <- readIORef files
  let text' = renderWithContext (log_default_user_context flags)
      at f = mapSpan (\p -> f (Map.findWithDefault p p known)) loc
  case cls of
    MCDiagnostic SevIgnore _ _ -> pure ()
    MCDiagnostic {} -> do
      caret <- getCaretDiagnostic cls (at id)
      sayErr h ("\n" ++ text' (mkLocMessageWarningGroups (log_show_warn_groups flags) cls (at (under root)) msg $+$ caret))
    MCFatal -> sayErr h (text' msg)
    _ -> forM_ (lines (text' msg)) (say h)

mapSpan :: (FilePath -> FilePath) -> SrcSpan -> SrcSpan
mapSpan f = \case
  RealSrcSpan s b -> RealSrcSpan (mkRealSrcSpan (loc (realSrcSpanStart s)) (loc (realSrcSpanEnd s))) b
  other -> other
  where loc l = mkRealSrcLoc (mkFastString (f (unpackFS (srcLocFile l)))) (srcLocLine l) (srcLocCol l)

-- | Run with standard output and error sent to the client, for what Template Haskell code prints.
outputTo :: Fd -> Ghc a -> Ghc a
outputTo conn act = reifyGhc $ \s -> bracket redirect restore (\_ -> reflectGhc act s)
  where
    redirect = do
      flush
      saved <- (,) <$> dup stdOutput <*> dup stdError
      _ <- dupTo conn stdOutput
      _ <- dupTo conn stdError
      pure saved
    restore (o, e) = do
      flush
      _ <- dupTo o stdOutput
      _ <- dupTo e stdError
      closeFd o >> closeFd e
    flush = ignoringIO (hFlush stdout) >> ignoringIO (hFlush stderr)

-- ---------------------------------------------------------------------------------------------
-- The session

type Targets = Map.Map UnitId [Target]

-- | Puts files with dumps where the options of a unit say, whose folder is one of @folders@. GHC names these files after the module's path from there, but here
-- modules have absolute paths, and then the files would lie beside the sources.
dumpInPlace :: [FilePath] -> DumpAction -> DumpAction
dumpInPlace folders dump flags = dump $ case [d | d <- sortOn (negate . length) folders, (d ++ "/") `isPrefixOf` log_dump_prefix flags] of
  d : _ | Just to <- log_dump_dir flags -> flags {log_dump_dir = Just (d </> to), log_dump_prefix = makeRelative d (log_dump_prefix flags)}
  _ -> flags

-- | Set up every component as a home unit. This follows @initMulti@ in GHC's own driver. Also says
-- which directory each belongs to.
--
-- GHC doesn't follow the headers that lie in its folder for temporary files. That is @/tmp@ on Linux, where a project may be too, so it gets a
-- folder of its own: @temporary@.
openUnits :: FilePath -> Int -> [(FilePath, FilePath)] -> Ghc (Targets, Map.Map UnitId FilePath)
openUnits temporary jobs units = do
  start <- getSessionDynFlags
  startLogger <- getLogger
  -- Shared libraries only: the same objects serve linking and Template Haskell. Files with dumps keep the names that they have for static code,
  -- which is what cabal has GHC make first.
  (dynamic, _, _) <- parseDynamicFlags startLogger start (map (mkGeneralLocated "fhc") ["-dynamic", "-fno-dump-with-ways", "-tmpdir", temporary])
  fhc <- liftIO (mfilter (not . null) <$> lookupEnv "FHC_PROGRAM")
  let initial = maybe id callFhc fhc dynamic
        { ghcMode = CompManager
        , ghcLink = NoLink
        , backend = ncgBackend
#if __GLASGOW_HASKELL__ >= 908
        , parMakeCount = Just (ParMakeThisMany jobs)
#else
        , parMakeCount = Just jobs
#endif
        , verbosity = 1
        }
  -- This also starts the interpreter that runs Template Haskell.
  setTopSessionDynFlags initial
  parsed <- forM (map snd units) $ \file -> do
    args <- liftIO (lines <$> readFile file)
    logger <- getLogger
    (flags, rest, warns) <- parseDynamicFlags logger initial (map (mkGeneralLocated file) (filter (not . null) args))
    liftIO $
#if __GLASGOW_HASKELL__ >= 908
      printOrThrowDiagnostics logger (initPrintConfig flags) (initDiagOpts flags) (GhcDriverMessage <$> warns)
#else
      handleFlagWarnings logger (initPrintConfig flags) (initDiagOpts flags) warns
#endif
    let (flags', srcs, _) = parseTargetFiles flags (map unLoc rest)
        (hs, other) = partition isHaskellishTarget srcs
        objs = [o | (o, _) <- other, ".o" `isSuffixOf` o]
    pure (flags' {ldInputs = map (FileOption "") objs ++ ldInputs flags'}, map fst hs)
  hsc_env <- getSession
  let logger = hsc_logger hsc_env
      home = Set.fromList (map (homeUnitId_ . fst) parsed)
  -- fhc gives every unit the same package databases, so read them once.
#if __GLASGOW_HASKELL__ < 914
  databases <- liftIO (newIORef Nothing)
#endif
  units' <- forM (map fst parsed) $ \flags -> do
#if __GLASGOW_HASKELL__ >= 914
    (state, homeUnit, constants) <- liftIO $ State.initUnits logger flags (hscUIC hsc_env) home
    nothing <- liftIO emptyHomePackageTable
#else
    known <- liftIO (readIORef databases)
    (dbs, state, homeUnit, constants) <- liftIO $ State.initUnits logger flags known home
    liftIO (writeIORef databases (Just dbs))
    let nothing = emptyHomePackageTable
#endif
    updated <- liftIO (updatePlatformConstants flags constants)
    pure (homeUnitId_ flags, HomeUnitEnv
      { homeUnitEnv_units = state
#if __GLASGOW_HASKELL__ < 914
      , homeUnitEnv_unit_dbs = Just dbs
#endif
      , homeUnitEnv_dflags = updated
      , homeUnitEnv_hpt = nothing
      , homeUnitEnv_home_unit = Just homeUnit
      })
  let graph = unitEnv_new (Map.fromList units')
  let active = case unitEnv_keys graph of
        us | u : _ <- Set.toList us -> u
           | otherwise -> homeUnitId_ initial
      flags = homeUnitEnv_dflags (unitEnv_lookup active graph)
  env <- liftIO $ initUnitEnv active graph (ghcNameVersion flags) (targetPlatform flags)
#if __GLASGOW_HASKELL__ >= 914
  setSession hsc_env {hsc_unit_env = env {ue_uic = hscUIC hsc_env}}
#else
  setSession hsc_env {hsc_unit_env = env}
#endif
  targets <- forM parsed $ \(f, srcs) -> do
    ts <- forM srcs $ \src -> guessTarget src (Just (homeUnitId_ f)) Nothing
    pure (homeUnitId_ f, ts)
  pure (Map.fromList targets, Map.fromList (zip (map fst targets) (map fst units)))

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

-- | A session that checks types and generates no code, except byte code for what Template Haskell
-- runs. Its interfaces live beside the build's and don't replace them. They also hold the modules' programs, so that a later
-- process gets its byte code from there. Otherwise it would have to compile all that a module with splices imports.
withoutCode :: HscEnv -> IO HscEnv
withoutCode env = do
  finder <- initFinderCache
  let quick d = (d `gopt_set` Opt_WriteInterface `gopt_set` Opt_WriteIfSimplifiedCore `gopt_set` Opt_UseBytecodeRatherThanObjects)
        {backend = noBackend, hiDir = fmap (</> "check") (hiDir d)}
  pure (withFlags quick env) {hsc_FC = finder}

-- | Change the flags of every component.
withFlags :: (DynFlags -> DynFlags) -> HscEnv -> HscEnv
withFlags f env = env
  { hsc_dflags = f (hsc_dflags env)
  , hsc_unit_env = unitEnv {ue_home_unit_graph = fmap unit (ue_home_unit_graph unitEnv)}
  }
  where
    unitEnv = hsc_unit_env env
    unit u = u {homeUnitEnv_dflags = f (homeUnitEnv_dflags u)}

-- | One of the two sessions, and what survives from one request to the next.
data Side = Side
  { session :: IORef HscEnv
  , modules :: ModIfaceCache
  , hashes :: IORef (Map.Map FilePath ((UTCTime, Integer), Fingerprint))
    -- ^ Library hashes with the time and size of the file they belong to.
  , sources :: IORef (Map.Map FilePath FilePath)
    -- ^ Paths used in source locations, and the files they stand for.
  , texts :: IORef (Map.Map FilePath [(FilePath, Maybe UTCTime)])
    -- ^ The preprocessed texts of modules, and the files that each comes from, with their times.
  , work :: Work
  }

newSide :: IORef (Map.Map FilePath FilePath) -> Work -> HscEnv -> IO Side
newSide names work env = Side <$> newIORef (withOurHashes work env) <*> newCache <*> newIORef Map.empty <*> pure names <*> newIORef Map.empty <*> pure work

-- | How to carry out one request.
data How = How
  { force :: Bool
  , splices :: Bool
  , tell :: String -> IO ()
    -- ^ Sends a line to the client.
  }

request :: Side -> FilePath -> How -> Targets -> [String] -> Ghc Bool
request memory root how targets wanted = do
  before <- liftIO (readIORef (session memory))
  started <- liftIO getCurrentTime
  current <- liftIO (currentTexts memory)
  when (splices how) $ () <$ liftIO (forkIO (openLibraries before))
  setSession (if force how then forcing gopt_set before else setModuleGraph (remembered current (hsc_mod_graph before)) before)
  setTargets (concat chosen)
  r <- tryGhc $ do
    -- `depanalE` also checks that the units have the modules they list, which some modules can't tell.
#if __GLASGOW_HASKELL__ >= 914
    let look how' = how' mkUnknownDiagnostic Nothing [] False
#else
    let look how' = how' [] False
#endif
    (errs, graph) <- if any (':' `elem`) wanted then look depanalPartial else hidingOnly wanted (look depanalE)
    if not (isEmptyMessages errs)
      then throwErrors (fmap GhcDriverMessage errs)
      else do
        liftIO (noteTexts memory root started graph)
        located <- liftIO (relativeLocations memory graph)
        env <- getSession
        liftIO (startWriting (work memory) graph)
        liftIO (recallHashes memory (hashesIn (work memory) env))
        ok <- loadModules located
        liftIO (objectsWritten (work memory) (const True))
        liftIO (keepHashes memory (hashesIn (work memory) env))
        when (succeeded ok) $ getSession >>= \e -> liftIO (whatWasRead (tell how) e graph)
        pure (succeeded ok)
  liftIO (stopWriting (work memory))
  compiled <- liftIO (atomicModifyIORef' (compiling (work memory)) (\now -> ([], now)))
  after <- getSession
  liftIO (writeIORef (session memory) (if force how then forcing gopt_unset after else after))
  case r of
    Right ok -> pure ok
    Left e | Just UserInterrupt <- fromException e -> pure False
    -- GHC's runtime system tells the main thread alone, which has stopped the others by now.
    Left e | Just HeapOverflow <- fromException e -> liftIO (tell how ("\SOHo" ++ intercalate "\t" compiled) >> throwIO HeapOverflow)
    Left e -> do
      logger <- getLogger
      flags <- getSessionDynFlags
      liftIO $ case fromException e of
        Just (SourceError msgs) -> printMessages logger (initPrintConfig flags) (initDiagOpts flags) msgs
        Nothing -> putLogMsg logger (initLogFlags flags) MCFatal noSrcSpan (text (displayException e))
      pure False
  where
    -- GHC keeps the flags it saw a module with, so make it look again.
    forcing change env = setModuleGraph emptyMG (withFlags (`change` Opt_ForceRecomp) env)
    -- Drop modules whose text isn't simply their file, if what it is made from may differ now:
    -- GHC would reuse the old text. A preprocessor such as hspec-discover can always differ.
    remembered current graph = mkModuleGraph (filter (same current) (mgModSummaries' graph))
    same current node = case summaryOf node of
      Just ms -> isOwnText ms || ms_hspp_file ms `Set.member` current && not (gopt Opt_Pp (ms_hspp_opts ms))
      Nothing -> True
    loadModules = load' (Just (modules memory)) LoadAllTargets
#if __GLASGOW_HASKELL__ >= 908
      mkUnknownDiagnostic
#endif
      (Just (progress root))
    chosen | null wanted = Map.elems targets
           | otherwise = [picked (unitIdString u) ts | (u, ts) <- Map.toList targets]
    picked unit ts
      | unit `elem` wanted = ts
      | otherwise = case partition (\t -> (unit ++ ":" ++ nameOf t) `elem` wanted) ts of
          -- An import can lead to a module that cabal wasn't told of.
          (some, rest) | length some == length (filter ((unit ++ ":") `isPrefixOf`) wanted) -> some
                       | otherwise -> some ++ rest
    nameOf t = case targetId t of
      TargetModule m -> moduleNameString m
      TargetFile {} -> "Main"

-- | Runs something while only the units that are wanted hide modules. GHC takes it for an error when a unit hides one that the module graph lacks, and it lacks all of the other units.
hidingOnly :: [String] -> Ghc a -> Ghc a
hidingOnly wanted act | null wanted = act
hidingOnly wanted act = do
  graph <- ue_home_unit_graph . hsc_unit_env <$> getSession
  let set g = modifySession (\e -> e {hsc_unit_env = (hsc_unit_env e) {ue_home_unit_graph = g}})
      open u | unitIdString (homeUnitId_ flags) `elem` wanted = u
             | otherwise = u {homeUnitEnv_dflags = flags {hiddenModules = none}}
        where flags = homeUnitEnv_dflags u
#if __GLASGOW_HASKELL__ >= 914
      none = emptyUniqSet
#else
      none = Set.empty
#endif
  set (fmap open graph)
  act `MC.finally` set graph

-- | Reads the interfaces of packages that the last process needed, many side by side. GHC reads one when a name leads to it, and then the module
-- that is being compiled waits.
readAhead :: HscEnv -> FilePath -> IO ()
readAhead env list = do
  known <- readFile list `catch` \e -> const (pure "") (e :: IOException)
  left <- newIORef [mkModule (stringToUnit unit) (mkModuleName name) | [unit, name] <- map words (lines known)]
  let next = atomicModifyIORef' left (\case { [] -> ([], Nothing); m : ms -> (ms, Just m) }) >>= mapM_ (\m -> load m >> next)
      load m = try (() <$ (initIfaceCheck (text "fhc") env (loadInterface (text "fhc") m ImportBySystem))) :: IO (Either SomeException ())
  threads <- getNumCapabilities
  replicateM_ threads (forkIO next)

-- | Writes down which interfaces of packages have been read. After a build of everything these are too many to read ahead.
noteRead :: HscEnv -> FilePath -> IO ()
noteRead env list = do
  known <- eucEPS (ue_eps (hsc_unit_env env))
  let modules' = moduleEnvKeys (eps_PIT known)
  when (length modules' <= 1000) . ignoringIO $ do
    writeFile (list ++ ".new") (unlines [unitString (moduleUnit m) ++ " " ++ moduleNameString (moduleName m) | m <- modules'])
    renameFile (list ++ ".new") list

-- | Opens the packages' libraries, the topmost first: each brings all it needs. GHC does it for the first
-- splice, one by one from the bottom, which takes longer, and every thread waits for it.
openLibraries :: HscEnv -> IO ()
openLibraries env = forM_ (reverse (Map.elems (unitEnv_graph (hsc_HUG env)))) $ \home -> do
  let state = homeUnitEnv_units home
      flags = homeUnitEnv_dflags home
      names u = map (platformHsSOName (targetPlatform flags)) (unitHsLibs (ghcNameVersion flags) (ways flags) u)
  forM_ (mapMaybe (State.lookupUnitId state) (State.preloadUnits state)) $ \u -> do
    files <- filterM doesFileExist [dir </> name | dir <- collectLibraryDirs (ways flags) [u], name <- names u]
    forM_ files $ \file -> try (dlopen file [RTLD_LAZY, RTLD_LOCAL]) :: IO (Either IOException DL)

-- ---------------------------------------------------------------------------------------------
-- Changes to how GHC compiles one module

-- | What the hooks share.
data Work = Work
  { writing :: IORef [Writing]
    -- ^ The object files begun since the request came in.
  , alongside :: IORef Bool
    -- ^ Whether modules may be compiled while the object files of their imports are being written.
  , compiling :: IORef [FilePath]
    -- ^ The sources whose types are being checked and whose splices run, or were when the request was stopped.
  , directories :: Map.Map UnitId FilePath
    -- ^ Where cabal would run GHC.
  , current :: TVar Current
  , quiet :: Logger
    -- ^ For code generation. A module's own logger doesn't last that long.
  , dropping :: MVar ()
    -- ^ Held by 'dropOldCode'.
  , fileHashes :: IORef (Map.Map FilePath Fingerprint)
    -- ^ See 'withOurHashes'.
  }

-- | An object file being written: its module, the thread at work, and how it ended.
data Writing = Writing Module ThreadId (MVar (Either SomeException ()))

-- | The process's current directory, how many threads count on it, and whether one of them is still
-- on its way there.
data Current = Current {at :: FilePath, users :: Int, moving :: Bool}

newWork :: Map.Map UnitId FilePath -> Ghc Work
newWork dirs = do
  logger <- liftIO . makeThreadSafe =<< getLogger
  here <- liftIO getCurrentDirectory
  liftIO $ Work <$> newIORef [] <*> newIORef True <*> newIORef [] <*> pure dirs <*> newTVarIO (Current here 0 False) <*> pure logger <*> newMVar () <*> newIORef Map.empty

-- | Two differences from what GHC does by itself. Importers don't wait for a module's object file: they
-- need only its interface, which without optimization doesn't depend on the code. And Template
-- Haskell code runs in the directory where cabal would run GHC.
hooks :: Work -> Hooks
hooks work = emptyHooks
  { runPhaseHook = Just (PhaseHook phase)
  , runMetaHook = Just $ \request' expr -> do
      -- From when the code is ready to when it has run.
      leave <- liftIO (newIORef (pure ()))
      let ready env place core = do
            code <- compile env place core
            mask_ $ enter work env >>= writeIORef leave
            pure code
          with env = env {hsc_hooks = (hsc_hooks env) {hscCompileCoreExprHook = Just ready}}
      updTopEnv with (defaultRunMeta request' expr) `MC.finally` liftIO (join (readIORef leave))
  }
  where
    compile env place core = do
      -- The interpreter is about to load the object files of what this code uses.
      let names = map varName (exprSomeFreeVarsList (isExternalName . varName) core)
          used = loadedWith (hsc_mod_graph env) (mapMaybe nameModule_maybe names)
      objectsWritten work ((`Set.member` used) . nodeOf)
      dropOldCode work env used
      hscCompileCoreExpr' env place core
    phase :: TPhase a -> IO a
    phase = \case
      this@(T_Hsc env summary) -> do
        let source = msHsFilePath summary
        atomicModifyIORef' (compiling work) (\now -> (source : now, ()))
        result@(FrontendTypecheck checked, _) <- runPhase this `catch` \e -> do
          when (isNothing (fromException e :: Maybe SomeAsyncException)) (compiled source)
          throwIO e
        compiled source
        -- GHC looks at these files again before the next build, and then from another directory.
        forM_ (directoryOf work env) $ \dir -> modifyIORef' (tcg_dependent_files checked) (map (dir </>))
        pure result
      -- Without code there is only this interface, and GHC has written it.
      T_HscPostTc env summary checked warnings hash -> runPhase (T_HscPostTc env summary checked warnings hash) >>= \case
        HscUpdate full | gopt Opt_WriteInterface (hsc_dflags env) -> do
          let interface = withoutPackages full
          hscMaybeWriteIface (hsc_logger env) (hsc_dflags env) True interface Nothing (ms_location summary)
          pure (HscUpdate interface)
        other -> pure other
      T_HscBackend pipe env name source place full@HscRecomp {} -> do
        -- GHC doesn't write an interface that is as it remembers it, but somebody may have deleted the file since.
        there <- doesFileExist (ml_hi_file place)
        let made = full {hscs_partial_iface = withoutPackages (hscs_partial_iface full), hscs_old_iface_hash = if there then hscs_old_iface_hash full else Nothing}
        may <- readIORef (alongside work)
        if may && isApart (hsc_dflags env) then writeObject work pipe env place made else runPhase (T_HscBackend pipe env name source place made)
      -- The object file that 'writeObject' promised.
      T_As _ _ _ (Just place) file | file == ml_obj_file place -> pure file
      this -> runPhase this
    compiled source = atomicModifyIORef' (compiling work) (\now -> (delete source now, ()))
    isApart flags = isNative flags && gopt Opt_OmitInterfacePragmas flags
      && not (gopt Opt_BuildDynamicToo flags || gopt Opt_ByteCodeAndObjectCode flags)
    isNative flags = case backendPostHscPipeline (backend flags) of
      NcgPostHscPipeline -> True
      _ -> False

-- | What a module depends on, as its interface has it.
usagesOf :: ModIface -> [Usage]
#if __GLASGOW_HASKELL__ >= 914
usagesOf = concat . mi_usages
#else
usagesOf = mi_usages
#endif

-- | An interface that doesn't say which modules and libraries of packages the module depends on. A package's id stands for all that is in it,
-- and GHC notices when a module's imports come from another one. A new process would otherwise read hundreds of interfaces and compute the
-- hashes of a hundred libraries to find out that they are the same as before.
withoutPackages :: ModIface_ stage -> ModIface_ stage
#if __GLASGOW_HASKELL__ >= 914
withoutPackages interface = set_mi_self_recomp (fmap (\r -> r {mi_sr_usages = filter (not . ofPackage) (mi_sr_usages r)}) (mi_self_recomp_info interface)) interface
#elif __GLASGOW_HASKELL__ >= 912
withoutPackages interface = set_mi_usages (filter (not . ofPackage) (mi_usages interface)) interface
#else
withoutPackages interface = interface {mi_usages = filter (not . ofPackage) (mi_usages interface)}
#endif
  where
    ofPackage = \case
      UsagePackageModule {} -> True
      u@UsageFile {} -> any (`isSuffixOf` pathOf u) [".dylib", ".so", ".a"]
      _ -> False

-- | The file that a module depends on.
pathOf :: Usage -> FilePath
#if __GLASGOW_HASKELL__ >= 908
pathOf = unpackFS . usg_file_path
#else
pathOf = usg_file_path
#endif

-- | Writes the interface, and starts a thread that writes the object file. GHC's own
-- @runHscBackendPhase@ and @hscGenBackendPipeline@ do the same things one after another.
writeObject :: Work -> PipeEnv -> HscEnv -> ModLocation -> HscBackendAction -> IO ([FilePath], ModIface, HomeModLinkable, FilePath)
writeObject work pipe env place made = do
#if __GLASGOW_HASKELL__ >= 912
  interface <- mkFullIface env (hscs_partial_iface made) Nothing Nothing NoStubs []
#else
  interface <- mkFullIface env (hscs_partial_iface made) Nothing Nothing
#endif
  hscMaybeWriteIface (hsc_logger env) (hsc_dflags env) False interface (hscs_old_iface_hash made) (hscs_mod_location made)
  -- GHC deletes a module's temporary files when it is done with it, so keep a list of our own.
  files <- forkTmpFsFrom (hsc_tmpfs env)
  let own = env {hsc_logger = quiet work, hsc_tmpfs = files}
      -- Debug information names the current directory.
      write | debugLevel (hsc_dflags env) > 0 = bracket (enter work env) id (const write')
            | otherwise = write'
      write' = bracket (newIORef []) (readIORef >=> mapM_ (killThread . worker)) $ \parts -> do
        wanted <- phaseOutputFilenameNew (As False) pipe own (Just place)
        let inParts = own {hsc_hooks = (hsc_hooks own) {cmmToRawCmmHook = Just (translate own place parts)}}
        (assembly, stub, foreigns, _, _) <- hscGenHardCode inParts (hscs_guts made) (hscs_mod_location made) wanted
        putTogether parts assembly
        others <- (++) <$> mapM (compileStub own) (maybeToList stub) <*> mapM (uncurry (compileForeign own)) foreigns
        object <- runPhase (T_As False pipe own (Just place) assembly)
        () <$ runPhase (T_MergeForeign pipe own object others)
  ended <- newEmptyMVar
  mask_ $ do
    thread <- forkIOWithUnmask $ \unmask ->
      try (unmask write `finally` cleanCurrentModuleTempFiles (quiet work) files) >>= putMVar ended
    atomicModifyIORef' (writing work) (\w -> (Writing (cg_module (hscs_guts made)) thread ended : w, ()))
  -- A module whose splices ran this code is compiled again if the object file's hash has changed. So whoever wants to know the hash waits for the new
  -- file: GHC would take that of the old one, which is still there.
  let hash = unsafePerformIO (readMVar ended >>= either (const (pure fingerprint0)) (const (getFileHash (ml_obj_file place))))
  atomicModifyIORef' (hashesIn work env) (\known -> (Lazy.insert (ml_obj_file place) hash known, ()))
  pure ([], interface, emptyHomeModInfoLinkable, ml_obj_file place)

#if __GLASGOW_HASKELL__ < 912
type CgStream = Stream IO
#endif

-- | A piece of a module's assembly: its file, and the thread that writes it.
data Part = Part {file :: FilePath, worker :: ThreadId, done :: MVar (Either SomeException ())}

-- | Turns the functions of a module into assembly, many side by side: that is half of the work of
-- generating code, and no function's text depends on another's. What GHC gets to see is the end of
-- the module, or all of a small one.
translate :: HscEnv -> ModLocation -> IORef [Part] -> DynFlags -> Maybe Module -> CgStream CmmGroupSRTs a -> IO (CgStream RawCmmGroup a)
translate env place parts flags home groups = do
  raw <- cmmToRawCmm logger (targetProfile flags) groups
  waiting <- newIORef (0, [])
  pure $ do
    end <- Stream.consume raw step $ mapM_ $ \piece -> liftIO $ do
      (n, before) <- readIORef waiting
      let now = n + size piece
      if now < 200 then writeIORef waiting (now, piece : before) else do
        writeIORef waiting (0, [])
        start (reverse (piece : before))
    (_, rest) <- liftIO (readIORef waiting)
    Stream.yield (reverse rest)
    pure end
  where
    logger = hsc_logger env
#if __GLASGOW_HASKELL__ >= 912
    step = Stream.liftEff
#else
    step = liftIO
#endif
    size = \case
      CmmProc _ _ _ graph -> 1 + length (toBlockList graph)
      CmmData {} -> 1
    start some = forM_ home $ \m -> do
      to <- newTempName logger (hsc_tmpfs env) (tmpDir flags) TFL_CurrentModule "s"
      ended <- newEmptyMVar
#if __GLASGOW_HASKELL__ >= 912
      -- Local labels need numbers that no other part has. GHC counts those of the module's end from 0.
      before <- length <$> readIORef parts
      let native h code = () <$ runUDSMT (initDUniqSupply 'n' (fromIntegral (before + 1) `shiftL` 32)) (nativeCodeGen logger (toolSettings flags) (initNCGConfig flags m) place h code)
#else
      names <- mkSplitUniqSupply 'n'
      let native h = nativeCodeGen logger (toolSettings flags) (initNCGConfig flags m) place h names
#endif
      mask_ $ do
        thread <- forkIOWithUnmask $ \unmask -> putMVar ended =<< try (unmask (withFile to WriteMode $ \h -> native h (Stream.yield some)))
        modifyIORef' parts (Part to thread ended :)

-- | Puts the parts of a module's assembly before the end that GHC wrote.
putTogether :: IORef [Part] -> FilePath -> IO ()
putTogether parts assembly = do
  begun <- reverse <$> readIORef parts
  unless (null begun) $ do
    texts <- forM begun $ \part -> readMVar (done part) >>= either throwIO pure >> Bytes.readFile (file part)
    end <- Bytes.readFile assembly
    Text.writeFile assembly (Text.fromChunks (texts ++ [end]))

-- | Get ready for a request. GHC loads plugins from object files before it calls any hook, so if the
-- project has plugins of its own, every module waits for its imports.
startWriting :: Work -> ModuleGraph -> IO ()
startWriting work graph = do
  let plugins = Set.fromList (concatMap (pluginModNames . ms_hspp_opts) (mgModSummaries graph))
  writeIORef (writing work) []
  writeIORef (alongside work) (not (any ((`Set.member` plugins) . ms_mod_name) (mgModSummaries graph)))

-- | Wait for the object files of some modules, if they are being written. Fails if writing one did.
objectsWritten :: Work -> (Module -> Bool) -> IO ()
objectsWritten work wanted = do
  begun <- readIORef (writing work)
  forM_ [ended | Writing m _ ended <- begun, wanted m] $ readMVar >=> either throwIO pure

-- | Leave nothing running.
stopWriting :: Work -> IO ()
stopWriting work = readIORef (writing work) >>= mapM_ (\(Writing _ thread _) -> killThread thread)

-- | The modules that the interpreter loads when a splice uses the given ones.
loadedWith :: ModuleGraph -> [Module] -> Set.Set NodeKey
loadedWith graph = go Set.empty . map nodeOf
  where
    go seen = \case
      [] -> seen
      n : rest
        | n `Set.member` seen -> go seen rest
        | otherwise -> go (Set.insert n (Set.union seen below)) ([real k | k <- Set.toList below, k /= real k] ++ rest)
        where below = nodesBelow graph n
    -- An hs-boot file stands for a module that has to be loaded too.
    real = \case
      NodeKey_Module (ModNodeKeyWithUid (GWIB m _) unit) -> NodeKey_Module (ModNodeKeyWithUid (GWIB m NotBoot) unit)
      other -> other

#if __GLASGOW_HASKELL__ < 914
setModuleGraph :: ModuleGraph -> HscEnv -> HscEnv
setModuleGraph graph env = env {hsc_mod_graph = graph}
#endif

-- | All that a module depends on.
nodesBelow :: ModuleGraph -> NodeKey -> Set.Set NodeKey
#if __GLASGOW_HASKELL__ >= 914
nodesBelow graph n = Set.fromList (map mkNodeKey (concat (mgReachable graph n)))
#else
nodesBelow graph n = Map.findWithDefault Set.empty n (mgTransDeps graph)
#endif

-- | The module of a node in the graph, if it is one that has to be compiled.
summaryOf :: ModuleGraphNode -> Maybe ModSummary
summaryOf = \case
#if __GLASGOW_HASKELL__ >= 914
  ModuleNode _ (ModuleNodeCompile ms) -> Just ms
#else
  ModuleNode _ ms -> Just ms
#endif
  _ -> Nothing

-- | What a session knows about one of the project's modules once it is compiled.
compiledModule :: HscEnv -> UnitId -> ModuleName -> IO (Maybe HomeModInfo)
compiledModule env unit m = case unitEnv_lookup_maybe unit (hsc_HUG env) of
  Nothing -> pure Nothing
#if __GLASGOW_HASKELL__ >= 914
  Just home -> lookupHpt (homeUnitEnv_hpt home) m
#else
  Just home -> pure (lookupHpt (homeUnitEnv_hpt home) m)
#endif

nodeOf :: Module -> NodeKey
nodeOf m = NodeKey_Module (ModNodeKeyWithUid (GWIB (moduleName m) NotBoot) (moduleUnitId m))

-- | The interpreter keeps the code of home modules from earlier requests. If a module that a splice needs has
-- other code by now, have it load all of them anew: the rest may be bound to the old code.
dropOldCode :: Work -> HscEnv -> Set.Set NodeKey -> IO ()
dropOldCode work env needed = withMVar (dropping work) $ \_ -> do
  state <- getLoaderState (hscInterp env)
  forM_ state $ \s -> do
    infos <- sequence [compiledModule env unit m | NodeKey_Module (ModNodeKeyWithUid (GWIB m _) unit) <- Set.toList needed]
    when (any (isOld s) (catMaybes infos)) (unload (hscInterp env) env [])
  where
    isOld s info =
      let loaded = mapMaybe (`lookupModuleEnv` mi_module (hm_iface info)) [objs_loaded s, bcos_loaded s]
          now = catMaybes [homeModInfoObject info, homeModInfoByteCode info]
      in any ((`notElem` map linkableTime now) . linkableTime) loaded

directoryOf :: Work -> HscEnv -> Maybe FilePath
directoryOf work env = Map.lookup (homeUnitId_ (hsc_dflags env)) (directories work)

-- | Go to a unit's directory, once nobody needs to be elsewhere. The result ends the stay.
enter :: Work -> HscEnv -> IO (IO ())
enter work env = case directoryOf work env of
  Nothing -> pure (pure ())
  Just dir -> do
    move <- atomically $ do
      now <- readTVar (current work)
      let there = at now == dir
      unless (not (moving now) && (there || users now == 0)) retry
      writeTVar (current work) (Current dir (users now + 1) (not there))
      pure (not there)
    let change f = atomically (readTVar (current work) >>= writeTVar (current work) . f)
        leave = change (\c -> c {users = users c - 1})
    when move $ (setCurrentDirectory dir `onException` leave) `finally` change (\c -> c {moving = False})
    pure leave

-- | Whether what GHC parses is simply the module's file.
isOwnText :: ModSummary -> Bool
isOwnText ms = any (ms_hspp_file ms `isSuffixOf`) (ml_hs_file (ms_location ms))

-- | Note which files the modules' preprocessed texts come from. If one has changed since the request started, nobody knows which version the text is from.
noteTexts :: Side -> FilePath -> UTCTime -> ModuleGraph -> IO ()
noteTexts memory root started graph = do
  known <- readIORef (texts memory)
  let made = Map.fromList [(ms_hspp_file ms, map (root </>) (filesNamedIn text)) | ms <- mgModSummaries graph, not (isOwnText ms), Just text <- [ms_hspp_buf ms]]
      new = made `Map.difference` known
  times <- Map.filter (< started) <$> timesOf (concat (Map.elems new))
  writeIORef (texts memory) (Map.union (known `Map.intersection` made) (Map.map (map (\f -> (f, Map.lookup f times))) new))

-- | The preprocessed texts that would come out the same now, because none of their files has changed.
currentTexts :: Side -> IO (Set.Set FilePath)
currentTexts memory = do
  known <- readIORef (texts memory)
  now <- timesOf (map fst (concat (Map.elems known)))
  pure (Map.keysSet (Map.filter (all (\(f, time) -> isJust time && time == Map.lookup f now)) known))

timesOf :: [FilePath] -> IO (Map.Map FilePath UTCTime)
timesOf files = Map.mapMaybe id <$> Map.traverseWithKey (\f _ -> time f) (Map.fromList [(f, ()) | f <- files])
  where time f = either (const Nothing :: IOException -> Maybe UTCTime) Just <$> try (getModificationTime f)

-- | The files that the C preprocessor names in its output, as in @# 1 "include/limits.h" 1@.
filesNamedIn :: Buffer.StringBuffer -> [FilePath]
filesNamedIn text = [unpackFS (mkFastStringByteString file) | line <- Chars.lines bytes, Just ('#', _) <- [Chars.uncons line], _ : file : _ <- [Chars.split '"' line], Just (c, _) <- [Chars.uncons file], c /= '<']
  where bytes = fromForeignPtr (Buffer.buf text) (Buffer.cur text) (Buffer.len text)

-- | Tell the client which files the modules came from, and where their object files are.
whatWasRead :: (String -> IO ()) -> HscEnv -> ModuleGraph -> IO ()
whatWasRead send env graph = forM_ (mgModSummaries graph) $ \ms -> do
  let unit = ms_unitid ms
      record kind rest = send ("\SOH" ++ kind : intercalate "\t" (unitIdString unit : rest))
      file = maybe "" id (ml_hs_file (ms_location ms))
  if isBootSummary ms == IsBoot
    then record 'f' [file]
    else record 'm' [moduleNameString (ms_mod_name ms), file, ml_obj_file (ms_location ms)]
  compiled <- compiledModule env unit (ms_mod_name ms)
  forM_ compiled $ \info ->
    forM_ [pathOf u | u@UsageFile {} <- usagesOf (hm_iface info)] $ \f ->
      unless (any (`isSuffixOf` f) [".dylib", ".so", ".a", ".o", ".hi"]) (record 'f' [f])

-- | @[ 3 of 74] Compiling Data.Shape  ( geometry/src/Data/Shape.hs ) [Source file changed]@
progress :: FilePath -> Messager
progress root env (n, total) recomp node = case (recomp, summaryOf node) of
  (NeedsRecompile why, Just ms) ->
    logInfo (hsc_logger env) $ withPprStyle defaultUserStyle $
      brackets (text (pad (show n)) <+> text "of" <+> int total) <+> text "Compiling"
        <+> text (padRight (moduleNameString (ms_mod_name ms)))
        <+> parens (text (' ' : maybe "" (under root) (ml_hs_file (ms_location ms)) ++ " "))
        <+> case why of
              MustCompile -> empty
              RecompBecause reason -> brackets (ppr reason)
  _ -> pure ()
  where
    pad s = replicate (length (show total) - length s) ' ' ++ s
    padRight s = s ++ replicate (16 - length s) ' '

under :: FilePath -> FilePath -> FilePath
under root file = case splitAt (length root) file of
  (r, '/' : rest) | r == root -> rest
  _ -> file

-- | Cabal compiles a package from its own directory, so source locations that end up in programs
-- (@HasCallStack@, test reports) are relative to it. Do the same, unless two components have a
-- file of the same relative name. Modules that went through a preprocessor name their own files.
relativeLocations :: Side -> ModuleGraph -> IO ModuleGraph
relativeLocations memory graph = do
  dirs <- nubDirs <$> mapM packageDir [f | ms <- mgModSummaries graph, Just f <- [ml_hs_file (ms_location ms)]]
  let relative f = case [under d f | d <- dirs, under d f /= f] of
        r : _ -> r
        [] -> f
      files = [f | ms <- mgModSummaries graph, Just f <- [ml_hs_file (ms_location ms)]]
      uses = Map.fromListWith (++) [(relative f, [f]) | f <- files]
      fix ms = case ml_hs_file (ms_location ms) of
        Just f | ms_hspp_file ms == f, Just [_] <- Map.lookup (relative f) uses -> ms {ms_hspp_file = relative f}
        _ -> ms
  modifyIORef' (sources memory) (Map.union (Map.fromList [(r, f) | (r, [f]) <- Map.toList uses]))
  pure (mapMG fix graph)
  -- A package's directory may lie in that of another one, so the longest comes first.
  where nubDirs = Set.toDescList . Set.fromList . concat

-- | The nearest directory above a file that holds a @.cabal@ file.
packageDir :: FilePath -> IO [FilePath]
packageDir file = go (takeDirectory file)
  where
    go d | d == "/" || d == "." = pure []
         | otherwise = do
             names <- listDirectory d `catch` \e -> const (pure []) (e :: IOException)
             if any (".cabal" `isSuffixOf`) names then pure [d] else go (takeDirectory d)

-- | A module that uses Template Haskell depends on every library its splices could load, by hash.
-- GHC hashes them all again on each build, which costs more than most rebuilds. Reuse a hash
-- while the file's time and size stay the same.
recallHashes :: Side -> IORef (Map.Map FilePath Fingerprint) -> IO ()
recallHashes memory cache = do
  known <- readIORef (hashes memory)
  current <- fmap concat . forM (Map.toList known) $ \(file, (seen, hash)) -> do
    now <- stamp file
    pure [(file, hash) | now == Just seen]
  atomicModifyIORef' cache (\m -> (Map.union m (Map.fromList current), ()))

keepHashes :: Side -> IORef (Map.Map FilePath Fingerprint) -> IO ()
keepHashes memory cache = do
  known <- readIORef (hashes memory)
  now <- readIORef cache
  added <- fmap concat . forM (Map.toList now) $ \(file, hash) ->
    if not (any (`isSuffixOf` file) [".dylib", ".so", ".a"]) || Map.member file known then pure [] else do
      s <- stamp file
      pure [(file, (t, hash)) | Just t <- [s]]
  modifyIORef' (hashes memory) (Map.union (Map.fromList added))

-- | The hashes of files that GHC has computed since the last load.
hashesIn :: Work -> HscEnv -> IORef (Map.Map FilePath Fingerprint)
-- | GHC 9.12 keeps that table to itself, so there it gets one of ours.
withOurHashes :: Work -> HscEnv -> HscEnv
#if __GLASGOW_HASKELL__ >= 912
hashesIn work _ = fileHashes work
withOurHashes work env = env {hsc_FC = (hsc_FC env) {lookupFileCache = look, flushFinderCaches = \units -> flushFinderCaches (hsc_FC env) units >> writeIORef (fileHashes work) Map.empty}}
  where
    look file = Map.lookup file <$> readIORef (fileHashes work) >>= \case
      Just hash -> pure hash
      Nothing -> do
        hash <- getFileHash file
        atomicModifyIORef' (fileHashes work) (\known -> (Map.insert file hash known, ()))
        pure hash
#else
hashesIn _ = fcFileCache . hsc_FC
withOurHashes _ = id
#endif

stamp :: FilePath -> IO (Maybe (UTCTime, Integer))
stamp file = (Just <$> ((,) <$> getModificationTime file <*> getFileSize file))
  `catch` \e -> const (pure Nothing) (e :: IOException)

-- | GHC's own cache forgets everything a load didn't visit. This one keeps it, because the next
-- request may ask for other components. GHC checks each entry against its source before use.
newCache :: IO ModIfaceCache
newCache = do
  ref <- newIORef Map.empty
  pure ModIfaceCache
    { iface_clearCache = Map.elems <$> readIORef ref
    , iface_addToCache = \c -> do
        key <- evaluate (forceList (keyOf (ppr c)))
        atomicModifyIORef' ref (\m -> (Map.insert key c m, ()))
    }
  where
    -- GHC doesn't export an entry's fields, but it prints as "CachedIface unit:Module ...", with
    -- the name followed by a SOURCE pragma for an hs-boot file.
    keyOf d = take 2 (drop 1 (words (renderWithContext defaultSDocContext d)))
    forceList ws = sum (map length ws) `seq` ws
