-- Oracle: dump GHC's own token stream for each file, one token per line:  line:col-line:col <constructor>
module Main where
import GHC.Parser.Lexer
import GHC.Parser.Header (getOptions)
import GHC.Data.StringBuffer
import GHC.Data.FastString
import GHC.Types.SrcLoc
import GHC.Driver.Session
import GHC.Driver.Config.Parser
import GHC
import GHC.Data.EnumSet as ES
import System.Environment
import System.IO
import Control.Monad
import Control.Monad.IO.Class

main :: IO ()
main = do
  libdir : out : exts : files <- getArgs
  fs <- lines <$> readFile (head files)
  h <- openFile out WriteMode
  runGhc (Just libdir) $ do
    df0 <- getSessionDynFlags
    let on = foldl xopt_set (lang_set df0 (Just GHC2021)) [ e | w <- words exts, Just e <- [lookup w [ (flagSpecName s, flagSpecFlag s) | s <- xFlags ]] ]
    forM_ fs $ \f -> liftIO $ do
      buf <- hGetStringBuffer f
      let (_, opts) = getOptions (initParserOpts on) buf f
      (df1, _, _) <- parseDynamicFilePragma on opts
      let popts = initParserOpts df1
          loc = mkRealSrcLoc (fsLit f) 1 1
      hPutStrLn h ("FILE " ++ f)
      case lexTokenStream popts buf loc of
        POk _ toks -> forM_ toks $ \(L sp t) -> case sp of
          RealSrcSpan s _ -> hPutStrLn h (show (srcSpanStartLine s) ++ ":" ++ show (srcSpanStartCol s) ++ "-" ++ show (srcSpanEndLine s) ++ ":" ++ show (srcSpanEndCol s) ++ " " ++ head (words (show t ++ " ?")))
          _ -> pure ()
        PFailed _ -> hPutStrLn h "LEXFAIL"
  hClose h
