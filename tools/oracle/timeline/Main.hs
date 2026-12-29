{-# LANGUAGE CPP, MagicHash, UnliftedFFITypes #-}
-- | GHC with its counter of unique numbers in view: compiles one module as `ghc -c` does, and prints the counter before each message of
-- GHC's traces.
--
-- > timeline OUT GHC-ARGS..
--
-- Each line of OUT is one message: the counter, then the message's first line. Which messages there are the options say: `-ddump-if-trace`,
-- `-ddump-rn-trace`, `-ddump-tc-trace`, `-ddump-cs-trace`. With `LINES=n` in the environment, n lines of each message.
--
-- With `STACK=TEXT` the first message that contains TEXT is followed by what GHC is evaluating then: that tells which function asks for something in an interface file.
-- `stack.py OUT` prints it with the names of the functions.
--
-- `session` follows `main'` of GHC's own ghc/Main.hs step by step, as in ../stages.
module Main (main) where

import Control.Monad
import Control.Monad.IO.Class
import Data.IORef
import Data.List (intercalate, isInfixOf)
import Data.Word
import Foreign.C (CInt (..), CString, withCString)
import Foreign.Ptr
import Foreign.Storable
import GHC.Conc (ThreadId (..), myThreadId)
import GHC.Exts (ThreadId#)
import System.Environment
import System.Exit
import System.IO
import System.IO.Unsafe (unsafePerformIO)

import GHC
import GHC.Driver.Config.Diagnostic
import GHC.Driver.Config.Logger (initLogFlags)
import GHC.Driver.Env
import GHC.Driver.Errors
import GHC.Driver.Errors.Types
import GHC.Driver.Monad (modifySession)
import GHC.Driver.Phases (StopPhase (..))
import GHC.Driver.Pipeline (oneShot)
import GHC.Driver.Session
import GHC.HandleEncoding (configureHandleEncoding)
import GHC.Runtime.Loader (initializeSessionPlugins)
import GHC.Types.Error (MessageClass (..))
import GHC.Types.Unique.Supply (initUniqSupply)
import GHC.Utils.Logger
import GHC.Utils.Outputable

foreign import ccall "&ghc_unique_counter64" uniqueCounter :: Ptr Word64
foreign import ccall safe "print_stack" printStack :: ThreadId# -> CString -> CInt -> IO ()

main :: IO ()
main = do
  configureHandleEncoding
  out : args <- getArgs
  n <- maybe 1 read <$> lookupEnv "LINES"
  stackAt <- newIORef =<< lookupEnv "STACK"
  h <- openFile out WriteMode
  hSetEncoding h utf8
  let say what message = do
        c <- peek uniqueCounter
        let ls = [l' | l <- lines message, let l' = dropWhile (== ' ') l, not (null l')]
        hPutStrLn h (show (c `mod` 2 ^ (56 :: Int)) ++ "\t" ++ what ++ "\t" ++ intercalate " | " (map (take 300) (take n ls)))
        wanted <- readIORef stackAt
        when (maybe False (`isInfixOf` message) wanted) $ do
          writeIORef stackAt Nothing
          hFlush h
          ThreadId me <- myThreadId
          withCString out $ \file -> printStack me file 400
          hSeek h SeekFromEnd 0
  defaultErrorHandler defaultFatalMessager defaultFlushOut (runGhc (Just LIBDIR) (session say args))
  say "end" ""
  hClose h

session :: (String -> String -> IO ()) -> [String] -> Ghc ()
session say args = do
  dflags0 <- getSessionDynFlags
  let dflags2 = dflags0 { ghcMode = OneShot, ghcLink = LinkBinary, verbosity = 1 }
  logger1 <- getLogger
  let logger2 = setLogFlags logger1 (initLogFlags dflags2)
  (dflags4, fileish, warns) <- parseDynamicFlags logger2 dflags2 (map (mkGeneralLocated "on the commandline") ("-no-link" : args))
  let logger4 = setLogFlags logger2 (initLogFlags dflags4)
  prettyPrintGhcErrors logger4 $ do
    failing $ liftIO $ printOrThrowDiagnostics logger4 (initPrintConfig dflags4) (initDiagOpts dflags4) (GhcDriverMessage <$> warns)
    let (dflags5, srcs, _objs) = parseTargetFiles dflags4 (map unLoc fileish)
        bad = [f | (f@('-' : _), _) <- srcs]
    unless (null bad) $ liftIO $ hPutStrLn stderr ("timeline: unknown flags " ++ unwords bad) >> exitWith (ExitFailure 2)
    _ <- setSessionDynFlags dflags5
    dflags6 <- getSessionDynFlags
    liftIO $ initUniqSupply (initialUnique dflags6) (uniqueIncrement dflags6)
    initializeSessionPlugins
    let toText ctx d = renderWithContext ctx d
        hook env = env { hsc_logger = pushLogHook logHook (pushDumpHook dumpHook (pushTraceHook traceHook (hsc_logger env))) }
        logHook old flags cls loc doc = say "log" (toText (log_default_user_context flags) doc) >> when (isError cls) (old flags cls loc doc)
        dumpHook _ flags _ _ title _ doc = say "dump" (toText (log_default_user_context flags) (text title $$ doc))
        -- What the simplifier tells with `-dverbose-core2core`: the names of the bindings that it comes to.
        traceHook :: TraceAction a -> TraceAction a
        traceHook _ flags title doc x = unsafePerformIO (x <$ say "trace" (toText (log_default_user_context flags) (text title <+> doc)))
    modifySession hook
    failing $ getSession >>= \e -> liftIO (oneShot e NoStop srcs)
  where
    failing = handleSourceError (\e -> printException e >> liftIO (exitWith (ExitFailure 1)))
    isError MCFatal = True
    isError (MCDiagnostic SevError _ _) = True
    isError _ = False
