-- | Many single modules in one session, for tests: what GHC makes of each, and what it says about it.
--
-- > stages --suite LIST --stage tc --dump DIR GHC-FLAGS..
--
-- A line of LIST has a name, a source file and GHC's flags for it, separated by tabs. Dumps go to @DIR/NAME@, and GHC's messages to
-- @DIR/NAME/messages@: a line has @error@ or @warning@, the first line and column, the last ones, the number of the diagnostic code and the
-- warning's flag, separated by tabs. The first line of the file is @accepted@, @refused@, or @failed@ and the exception. With @--texts@ after LIST,
-- @DIR/NAME/texts@ has what GHC prints for each message, between the lines @<<<@ and @>>>@.
--
-- Interface files of packages are read once for all modules. No code is generated. A module whose flags have @-hidir@ gets an interface file there, for
-- the modules after it that name the same folder; what such a module reads of others is forgotten when it is done, because another test may have modules
-- of the same names.
module Suite (run) where

import Control.Monad
import Control.Monad.Catch (SomeException, try)
import Control.Monad.IO.Class
import Data.IORef
import Data.List (intercalate)
import qualified Data.List.NonEmpty as NonEmpty
import System.Directory (createDirectoryIfMissing)
import System.FilePath ((</>))
import System.IO
import System.Timeout (timeout)

import GHC
import GHC.Driver.Env.Types
import GHC.Driver.Flags (warnFlagNames)
import GHC.Driver.Monad (modifySession, reflectGhc, reifyGhc)
import GHC.Driver.Phases (StopPhase (..))
import GHC.Driver.Pipeline (compileFile)
import GHC.Types.Error
import GHC.Unit.Env (ue_eps)
import GHC.Unit.External (euc_eps)
import GHC.Unit.Finder (flushFinderCaches)
import GHC.Utils.Logger (LogAction, defaultLogActionHPrintDoc, log_show_caret, log_show_warn_groups)
import GHC.Utils.Outputable (empty, getPprStyle, setStyleColoured, withPprStyle, ($+$))

import qualified Taps

-- | @run TEXTS STAGES DIR LIST@. The session has the flags that all modules share.
run :: Bool -> [String] -> FilePath -> FilePath -> Ghc ()
run texts stages dir list = do
  start <- getSession
  tests <- map (fields . filter (/= '\r')) . lines <$> liftIO (readFile list)
  forM_ tests $ \test -> case test of
    name : source : flags -> one start texts stages (dir </> name) source flags
    _ -> pure ()

fields :: String -> [String]
fields s = case break (== '\t') s of
  (a, _ : b) -> a : fields b
  (a, []) -> [a]

-- | Every module starts from the same session. What was read of other packages stays: that is behind a reference.
one :: HscEnv -> Bool -> [String] -> FilePath -> FilePath -> [String] -> Ghc ()
one start texts stages d source flags = do
  liftIO $ createDirectoryIfMissing True d
  tap <- liftIO $ Taps.new stages d []
  said <- liftIO $ newIORef []
  let external = euc_eps (ue_eps (hsc_unit_env start))
  before <- liftIO $ readIORef external
  file <- liftIO $ if texts then Just <$> openFile (d </> "texts") WriteMode else pure Nothing
  liftIO $ forM_ file (`hSetEncoding` utf8)
  setSession start { hsc_logger = pushLogHook (listen file said) (hsc_logger start) }
  end <- try $ reifyGhc $ \s -> timeout 60000000 $ reflectGhc (handleSourceError (\e -> False <$ printException e) (True <$ compiled tap)) s
  env <- getSession
  written <- liftIO $ try $ Taps.writeTrees tap env
  messages <- liftIO $ reverse <$> readIORef said
  let verdict = case (end, written) of
        (Left e, _) -> "failed\t" ++ oneLine (e :: SomeException)
        (_, Left e) -> "failed\t" ++ oneLine (e :: SomeException)
        (Right Nothing, _) -> "failed\ttime"
        (Right (Just ok), _) -> if ok then "accepted" else "refused"
  liftIO $ writeFile (d </> "messages") (unlines (verdict : messages))
  liftIO $ forM_ file hClose
  when several $ liftIO $ writeIORef external before
  setSession start
  where
    several = "-hidir" `elem` flags
    compiled tap = do
      shared <- getSessionDynFlags
      logger <- hsc_logger <$> getSession
      (own, _, _) <- parseDynamicFlags logger shared (map (mkGeneralLocated "on the commandline") (concat [["-fwrite-interface", "-fforce-recomp"] | several] ++ flags))
      setSessionDynFlags own
      modifySession (Taps.install tap)
      env <- getSession
      liftIO $ flushFinderCaches (hsc_FC env) (hsc_unit_env env)
      liftIO $ compileFile env NoStop (source, Nothing)
    oneLine = map (\c -> if c == '\n' then ' ' else c) . take 300 . show

-- | Keeps errors and warnings, and prints nothing. The file gets what @defaultLogAction@ would print.
listen :: Maybe Handle -> IORef [String] -> LogAction -> LogAction
listen file said _ flags kind place text = case kind of
  MCDiagnostic SevError reason code -> keep "error" reason code
  MCDiagnostic SevWarning reason code -> keep "warning" reason code
  _ -> pure ()
  where
    keep what reason code = do
      modifyIORef' said (intercalate "\t" (what : spot ++ [number code, flag (resolvedDiagnosticReason reason)]) :)
      forM_ file $ \h -> do
        hPutStr h "<<<\n\n"
        excerpt <- if log_show_caret flags then getCaretDiagnostic kind place else pure empty
        defaultLogActionHPrintDoc flags False h $ getPprStyle $ \style ->
          withPprStyle (setStyleColoured True style) (mkLocMessageWarningGroups (log_show_warn_groups flags) kind place text $+$ excerpt)
        hPutStr h ">>>\n"
    number = maybe "-" (show . diagnosticCodeNumber)
    flag (WarningWithFlags fs) = NonEmpty.head (warnFlagNames (NonEmpty.head fs))
    flag (WarningWithCategory _) = "category"
    flag WarningWithoutFlag = "-"
    flag ErrorWithoutFlag = "-"
    spot = case place of
      RealSrcSpan s _ -> map show [srcSpanStartLine s, srcSpanStartCol s, srcSpanEndLine s, srcSpanEndCol s]
      UnhelpfulSpan _ -> ["0", "0", "0", "0"]
