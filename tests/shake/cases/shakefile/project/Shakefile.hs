import Rules
import System.Environment
import System.Exit
import System.IO

main :: IO ()
main = do
    name <- getProgName
    args <- getArgs
    putStrLn (name ++ " " ++ show args ++ " " ++ rules)
    hPutStrLn stderr "done"
    case args of
        ["fail"] -> exitWith (ExitFailure 3)
        ["crash"] -> error "no such thing"
        _ -> pure ()
