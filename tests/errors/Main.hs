module Main where

import Control.Exception (catch, SomeException)
import System.IO

data Options = Options { verbose :: Bool, input :: FilePath }

parse :: [String] -> Either String Options
parse [file] = Options False file
parse ("-v" : file) = Right (Options True file)
parse _ = Left "usage"

main :: IO ()
main = do
  options <- parse ["a"]
  contents <- readFile (input options)
  let count = length (lines contents)
  putStrLn ("lines: " ++ count)
  if verbose options then hPutStrLn stderr "done"
  else return False
  result <- (readFile "b" `catch` \e -> return (show (e :: SomeException)))
  print result
