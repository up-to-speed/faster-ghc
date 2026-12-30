-- | Only GHC's parser, for many files in one session:
--
-- > stages --parse LIST DIR GHC-FLAGS..
--
-- A line of LIST has a name, a source file and GHC's flags for it, separated by tabs. GHC does what it does before it parses: it reads the file's pragmas,
-- takes the code out of a literate file and runs the C preprocessor. @DIR/NAME.ps@ gets the tree (stage @ps@, see "Syntax"), or @DIR/NAME.refused@ what GHC says
-- about the file. Nothing is looked up, so a file needs neither its package nor what it imports.
module Parse (run) where

import Control.Monad (forM_)
import Control.Monad.Catch (SomeException, try)
import Control.Monad.IO.Class
import Data.IORef
import System.FilePath ((</>))
import System.IO
import System.Timeout (timeout)

import GHC hiding (parseModule)
import GHC.Data.FastString (mkFastString)
import GHC.Data.StringBuffer (hGetStringBuffer)
import GHC.Driver.Config.Diagnostic (initDiagOpts)
import GHC.Driver.Config.Parser (initParserOpts)
import GHC.Driver.Env (HscEnv (..), hscSetFlags)
import GHC.Driver.Errors (printMessages)
import GHC.Driver.Errors.Types (GhcMessage (..))
import GHC.Driver.Monad (reflectGhc, reifyGhc)
import GHC.Driver.Pipeline (preprocess)
import GHC.Parser (parseModule)
import GHC.Parser.Lexer (P (..), ParseResult (..), getPsErrorMessages, getPsMessages, initParserState)
import GHC.Types.Error
import GHC.Types.SourceError (throwErrors)
import GHC.Types.SrcLoc (mkRealSrcLoc)
import GHC.Unit.Types (mainUnit)
import GHC.Utils.Logger (LogAction, defaultLogActionHPrintDoc)
import GHC.Utils.Outputable (getPprStyle, setStyleColoured, withPprStyle, ($+$))

import qualified Syntax

run :: FilePath -> FilePath -> Ghc ()
run list dir = do
  start <- getSession
  files <- lines <$> liftIO (readFile list)
  forM_ files $ \file -> case fields file of
    name : source : flags -> one start (dir </> name) source flags
    _ -> pure ()

fields :: String -> [String]
fields s = case break (== '\t') s of
  (a, _ : b) -> a : fields b
  (a, []) -> [a]

-- | Every file starts from the same session.
one :: HscEnv -> FilePath -> FilePath -> [String] -> Ghc ()
one start out source flags = do
  said <- liftIO $ newIORef []
  setSession start { hsc_logger = pushLogHook (\_ -> listen said) (hsc_logger start) }
  end <- try $ reifyGhc $ \s -> timeout 60000000 $ reflectGhc (handleSourceError (\e -> Nothing <$ printException e) (Just <$> parsed)) s
  case end of
    Right (Just (Just tree)) -> do
      written <- liftIO $ try $ Syntax.writeParsed (out ++ ".ps") (mkModule mainUnit (maybe (mkModuleName "Main") unLoc (hsmodName (unLoc tree)))) tree
      liftIO $ either (\e -> refused [("no tree: " ++) . (++ "\n") $ take 300 $ show (e :: SomeException)] []) pure written
    Right (Just Nothing) -> liftIO $ readIORef said >>= refused [] . reverse
    Right Nothing -> liftIO $ refused ["more than a minute\n"] []
    Left e -> liftIO $ refused [take 300 (show (e :: SomeException)) ++ "\n"] []
  setSession start
  where
    refused lines_ texts = withFile (out ++ ".refused") WriteMode $ \h -> do
      hSetEncoding h utf8
      mapM_ ($ h) texts
      mapM_ (hPutStr h) lines_
    parsed = do
      shared <- getSessionDynFlags
      env <- getSession
      (own, _, _) <- parseDynamicFlags (hsc_logger env) shared (map (mkGeneralLocated "on the commandline") flags)
      ready <- liftIO $ preprocess (hscSetFlags own env) source Nothing Nothing
      (dflags, file) <- either (throwErrors . fmap GhcDriverMessage) pure ready
      text <- liftIO $ hGetStringBuffer file
      case unP parseModule (initParserState (initParserOpts dflags) text (mkRealSrcLoc (mkFastString file) 1 1)) of
        PFailed s -> do
          -- GHC prints the warnings so far when it can't go on, but not before other errors of the parser.
          let (warnings, errors) = getPsMessages s
              (harmless, fatal) = partitionMessages warnings
          liftIO $ printMessages (hsc_logger env) NoDiagnosticOpts (initDiagOpts dflags) harmless
          throwErrors (GhcPsMessage <$> errors `unionMessages` fatal)
        POk s tree
          | isEmptyMessages (getPsErrorMessages s) -> pure tree
          | otherwise -> throwErrors (GhcPsMessage <$> getPsErrorMessages s)

-- | Keeps what would be printed.
listen :: IORef [Handle -> IO ()] -> LogAction
listen said flags kind place text = case kind of
  MCDiagnostic {} -> modifyIORef' said (write :)
  _ -> pure ()
  where
    write h = do
      excerpt <- getCaretDiagnostic kind place
      hPutStrLn h ""
      defaultLogActionHPrintDoc flags False h $ getPprStyle $ \style ->
        withPprStyle (setStyleColoured True style) (mkLocMessageWarningGroups False kind place text $+$ excerpt)
