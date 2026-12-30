{-# LANGUAGE CPP #-}
-- | GHC with taps: compiles modules as `ghc` does and writes the data at the boundaries between its back-end stages
-- as text, for `src/exact` to be written and tested against (docs/exact.md).
--
-- > stages --stage cmm,rawcmm --dump DIR [--each COMMAND] GHC-ARGS..
--
-- GHC-ARGS are those of `ghc --make` or `ghc -c`; `@FILE` stands for the arguments in a file. Each module M gives one
-- file `DIR/M.STAGE` per stage. Object and interface files are written as usual, so they belong to the same run.
-- With `--each`, runs `COMMAND FILE..` on the files of each module once its object file is there, then deletes them.
--
-- `session` follows `main'` of GHC's own ghc/Main.hs step by step, so that the unique numbers come out the same too.
module Main (main) where

import Control.Exception (finally)
import Control.Monad
import Control.Monad.IO.Class
import Data.List (isPrefixOf, partition)
import System.Directory
import System.Environment
import System.Exit
import System.IO

import GHC
import GHC.Driver.Config.Diagnostic
import GHC.Driver.Config.Logger (initLogFlags)
import GHC.Driver.Errors
import GHC.Driver.Errors.Types
import GHC.Driver.Monad (modifySession)
import GHC.Driver.Phases (StopPhase (..), isHaskellishTarget)
import GHC.Driver.Pipeline (compileFile, oneShot)
import GHC.Driver.Session
import GHC.HandleEncoding (configureHandleEncoding)
import GHC.ResponseFile (unescapeArgs)
import GHC.Runtime.Loader (initializeSessionPlugins)
import GHC.Types.Unique.Supply (initUniqSupply)
import GHC.Utils.Logger (setLogFlags)
import GHC.Utils.Monad (mapMaybeM)

import qualified Core
import qualified Iface
import qualified Parse
import qualified Suite
import qualified Taps

main :: IO ()
main = do
  hSetBuffering stdout LineBuffering
  hSetBuffering stderr LineBuffering
  configureHandleEncoding
  args <- concat <$> (getArgs >>= mapM expand)
  case args of
    ["--builtin", file] -> defaultErrorHandler defaultFatalMessager defaultFlushOut $ runGhc (Just LIBDIR) (liftIO (Core.writeBuiltin file))
    "--iface" : units : dir : flags -> createDirectoryIfMissing True dir >> interfaces (splitOn units) dir flags
    "--suite" : list : rest -> suite list rest
    "--parse" : list : dir : flags -> createDirectoryIfMissing True dir >> parse list dir flags
    _ -> compile args
  where
    expand ('@' : f) = unescapeArgs <$> readFile f
    expand a = pure [a]

-- | `--iface UNIT[,UNIT..] DIR GHC-FLAGS..`: what GHC loads from the interface files of these units.
interfaces :: [String] -> FilePath -> [String] -> IO ()
interfaces units dir flags = defaultErrorHandler defaultFatalMessager defaultFlushOut $ runGhc (Just LIBDIR) $ do
  dflags <- getSessionDynFlags
  logger <- getLogger
  (dflags', _, _) <- parseDynamicFlags logger dflags { ghcMode = OneShot } (map (mkGeneralLocated "on the commandline") flags)
  _ <- setSessionDynFlags dflags'
  env <- getSession
  liftIO $ mapM_ (Iface.writeUnit env dir) units

-- | `--suite LIST [--texts] --stage STAGES --dump DIR GHC-FLAGS..`: see "Suite".
suite :: FilePath -> [String] -> IO ()
suite list args = do
  (tap, flags) <- ours (filter (/= "--texts") args)
  defaultErrorHandler defaultFatalMessager defaultFlushOut $ runGhc (Just LIBDIR) $ do
    dflags <- getSessionDynFlags
    logger <- getLogger
    (shared, _, _) <- parseDynamicFlags logger dflags { ghcMode = OneShot, verbosity = 1 } (map (mkGeneralLocated "on the commandline") ("-fno-code" : flags))
    setSessionDynFlags shared
    Suite.run ("--texts" `elem` args) (Taps.stages tap) (Taps.dir tap) list

-- | `--parse LIST DIR GHC-FLAGS..`: see "Parse".
parse :: FilePath -> FilePath -> [String] -> IO ()
parse list dir args = defaultErrorHandler defaultFatalMessager defaultFlushOut $ runGhc (Just LIBDIR) $ do
  dflags <- getSessionDynFlags
  logger <- getLogger
  (shared, _, _) <- parseDynamicFlags logger dflags { ghcMode = OneShot } (map (mkGeneralLocated "on the commandline") args)
  setSessionDynFlags shared
  Parse.run list dir

compile :: [String] -> IO ()
compile args = do
  (tap, rest) <- ours args
  let (minusB, ghcArgs) = partition ("-B" `isPrefixOf`) rest
      (modes, flags) = partition (`elem` ["-c", "--make"]) ghcArgs
      libdir = if null minusB then LIBDIR else drop 2 (last minusB)
  createDirectoryIfMissing True (Taps.dir tap)
  defaultErrorHandler defaultFatalMessager defaultFlushOut
    (runGhc (Just libdir) $ session tap (modes == ["-c"]) (["-no-link" | "-c" `elem` modes] ++ flags))
    `finally` Taps.finish tap

ours :: [String] -> IO (Taps.Tap, [String])
ours = go [] "." [] []
  where
    go _ d e r ("--stage" : s : as) = go (splitOn s) d e r as
    go s _ e r ("--dump" : d : as) = go s d e r as
    go s d _ r ("--each" : c : as) = go s d (words c) r as
    go s d e r (a : as) = go s d e (a : r) as
    go s d e r [] = do
      let bad = filter (not . Taps.isStage) s
      when (null s || not (null bad)) $ do
        hPutStrLn stderr ("usage: stages --stage NAME[,NAME..] --dump DIR [--each COMMAND] GHC-ARGS..\nstages: " ++ unwords Taps.stageNames ++ " p00..p99")
        exitWith (ExitFailure 2)
      tap <- Taps.new s d e
      pure (tap, reverse r)

splitOn :: String -> [String]
splitOn s = case break (== ',') s of
  (a, _ : b) -> a : splitOn b
  (a, []) -> [a]

session :: Taps.Tap -> Bool -> [String] -> Ghc ()
session tap oneshot args = do
  dflags0 <- getSessionDynFlags
  let dflags2 = dflags0 { ghcMode = if oneshot then OneShot else CompManager, ghcLink = LinkBinary, verbosity = 1 }
  logger1 <- getLogger
  let logger2 = setLogFlags logger1 (initLogFlags dflags2)
  (dflags4, fileish, warns) <- parseDynamicFlags logger2 dflags2 (map (mkGeneralLocated "on the commandline") args)
  let logger4 = setLogFlags logger2 (initLogFlags dflags4)
  prettyPrintGhcErrors logger4 $ do
    failing $ liftIO $
      printOrThrowDiagnostics logger4 (initPrintConfig dflags4) (initDiagOpts dflags4) (GhcDriverMessage <$> warns)
    let (dflags5, srcs, _objs) = parseTargetFiles dflags4 (map unLoc fileish)
        bad = [f | (f@('-' : _), _) <- srcs]
    unless (null bad) $ liftIO $ hPutStrLn stderr ("stages: unknown flags " ++ unwords bad) >> exitWith (ExitFailure 2)
    _ <- setSessionDynFlags dflags5
    dflags6 <- getSessionDynFlags
    liftIO $ initUniqSupply (initialUnique dflags6) (uniqueIncrement dflags6)
    initializeSessionPlugins
    modifySession (Taps.install tap)
    failing $ if oneshot then getSession >>= \e -> liftIO (oneShot e NoStop srcs) else make srcs
  where
    failing = handleSourceError (\e -> printException e >> liftIO (exitWith (ExitFailure 1)))

-- | `doMake` and `initMake`
make :: [(String, Maybe Phase)] -> Ghc ()
make srcs = do
  let (hs_srcs, non_hs_srcs) = partition isHaskellishTarget srcs
  env <- getSession
  if null hs_srcs then liftIO (oneShot env NoStop srcs) else do
    o_files <- mapMaybeM (liftIO . compileFile env NoStop) non_hs_srcs
    dflags <- getSessionDynFlags
    _ <- setSessionDynFlags dflags { ldInputs = map (FileOption "") o_files ++ ldInputs dflags }
    targets <- forM hs_srcs $ \(f, p) -> guessTarget f Nothing p
    setTargets targets
    ok <- load LoadAllTargets
    when (failed ok) $ liftIO (exitWith (ExitFailure 1))
