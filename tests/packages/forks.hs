-- | Compiles the modules of a component exactly as `ghc -c` does, but starts only once: it reads the options and the package databases, and then forks a copy of itself for each module. A
-- copy begins with what a new GHC has at that point, so its files have the same bytes, down to the numbers in names. `each.py` compiles this program and uses it.
--
-- > forks LIBDIR WORD..
--
-- The words are those of `ghc -c` without the file and without what names its output. Each line of the standard input asks for a module, with a tab between these:
--
--   * a number for the answer
--   * the source file. Its name can begin with `./`, as in `ghc --make` for a module that it has found with `-i.`; `ghc -c` takes that away.
--   * the folder for files with dumps, and that for interfaces, or nothing if the words say which
--   * a file for what GHC says
--   * object files with code that the module's splices need, separated by spaces
--   * the object file and the interface to write
--   * the same for `-dynamic-too`, or nothing
--   * more options for this module, separated by spaces, or nothing
--
-- When a module is done, its number and GHC's exit code are a line of the standard output.
--
-- `session` follows `main'` of GHC's own ghc/Main.hs step by step.
module Main (main) where

import Control.Concurrent
import Control.Monad
import Control.Monad.IO.Class
import Data.IORef
import System.Environment
import System.Exit
import System.FilePath (normalise)
import System.IO
import System.Mem (performMajorGC)
import System.Posix.IO
import System.Posix.Process

import GHC
import GHC.Driver.Config.Diagnostic
import GHC.Driver.Config.Logger (initLogFlags)
import GHC.Driver.Env
import GHC.Driver.Errors
import GHC.Driver.Errors.Types
import GHC.Driver.Monad (Session (..), reflectGhc)
import GHC.Driver.Phases (StopPhase (..))
import GHC.Driver.Pipeline (oneShot)
import GHC.Driver.Session
import GHC.HandleEncoding (configureHandleEncoding)
import GHC.Runtime.Loader (initializeSessionPlugins)
import GHC.Types.Unique.Supply (initUniqSupply)
import GHC.Utils.CliOption (Option (..))
import GHC.Utils.Logger

main :: IO ()
main = do
  hSetBuffering stdout LineBuffering
  hSetBuffering stderr LineBuffering
  configureHandleEncoding
  libdir : args <- getArgs
  defaultErrorHandler defaultFatalMessager defaultFlushOut (runGhc (Just libdir) (session args))

session :: [String] -> Ghc ()
session args = do
  dflags0 <- getSessionDynFlags
  let dflags2 = dflags0 { ghcMode = OneShot, ghcLink = LinkBinary, verbosity = 1 }
  logger1 <- getLogger
  let logger2 = setLogFlags logger1 (initLogFlags dflags2)
  (dflags4, fileish, warns) <- parseDynamicFlags logger2 dflags2 (map (mkGeneralLocated "on the commandline") ("-no-link" : args))
  let logger4 = setLogFlags logger2 (initLogFlags dflags4)
  prettyPrintGhcErrors logger4 $ do
    failing $ liftIO $ printOrThrowDiagnostics logger4 (initPrintConfig dflags4) (initDiagOpts dflags4) (GhcDriverMessage <$> warns)
    unless (null fileish) $ liftIO $ hPutStrLn stderr ("forks: unknown words " ++ unwords (map unLoc fileish)) >> exitWith (ExitFailure 2)
    _ <- setSessionDynFlags dflags4
    dflags6 <- getSessionDynFlags
    liftIO $ initUniqSupply (initialUnique dflags6) (uniqueIncrement dflags6)
    initializeSessionPlugins
    env <- getSession
    -- So that no copy has to collect the garbage of the start.
    liftIO $ performMajorGC >> serve env

-- | What the options of the component are with more behind them. GHC says what it thinks of these as it does at its start.
optionsToo :: HscEnv -> [String] -> IO DynFlags
optionsToo env more = do
  here <- Session <$> newIORef env
  flip reflectGhc here $ failing $ do
    (d, _, warns) <- parseDynamicFlags (hsc_logger env) (hsc_dflags env) (map (mkGeneralLocated "on the commandline") more)
    liftIO $ printOrThrowDiagnostics (setLogFlags (hsc_logger env) (initLogFlags d)) (initPrintConfig d) (initDiagOpts d) (GhcDriverMessage <$> warns)
    pure d

failing :: Ghc a -> Ghc a
failing = handleSourceError (\e -> printException e >> liftIO (exitWith (ExitFailure 1)))

serve :: HscEnv -> IO ()
serve env = do
  answers <- newMVar ()
  let next = isEOF >>= \end -> unless end $ do
        line <- getLine
        _ <- forkIO (one answers env (fields line))
        next
  next

fields :: String -> [String]
fields s = case break (== '\t') s of
  (a, _ : rest) -> a : fields rest
  (a, []) -> [a]

one :: MVar () -> HscEnv -> [String] -> IO ()
one answers env [number, file, dumps, ifaces, says, objects, object, iface, dynObject, dynIface, more] = do
  -- Not while another thread writes an answer: then the copy would wait forever for the standard output, which that thread had locked.
  copy <- withMVar answers $ \_ -> forkProcess $ do
    out <- openFd says WriteOnly defaultFileFlags { creat = Just 0o644, trunc = True }
    nothing <- openFd "/dev/null" ReadOnly defaultFileFlags
    forM_ [(nothing, stdInput), (out, stdOutput), (out, stdError)] (uncurry dupTo)
    d <- if null more then pure (hsc_dflags env) else optionsToo env (words more)
    let given new old = if null new then old else Just new
        flags = d
          { outputFile_ = Just object, outputHi = Just iface, dynOutputFile_ = given dynObject (dynOutputFile_ d), dynOutputHi = given dynIface (dynOutputHi d)
          , dumpDir = given dumps (dumpDir d), hiDir = given ifaces (hiDir d), ldInputs = map (FileOption "") (words objects) ++ ldInputs d }
        env' = hscSetFlags flags env
    here <- Session <$> newIORef env'
    defaultErrorHandler defaultFatalMessager defaultFlushOut $
      reflectGhc (withCleanupSession (prettyPrintGhcErrors (hsc_logger env') (failing (liftIO (oneShot env' NoStop [(normalise file, Nothing)]))))) here
  status <- getProcessStatus True False copy
  let code = case status of
        Just (Exited ExitSuccess) -> 0
        Just (Exited (ExitFailure n)) -> n
        _ -> -1
  withMVar answers $ \_ -> putStrLn (number ++ "\t" ++ show code) >> hFlush stdout
one _ _ line = hPutStrLn stderr ("forks: not a module: " ++ show line) >> exitWith (ExitFailure 2)
