module Main (main) where

import Cases (cases)
import Control.Monad (unless)
import System.Environment (getArgs)
import System.Exit (exitFailure)

main :: IO ()
main = do
  args <- getArgs
  results <- cases
  mapM_ (\(name, ok) -> putStrLn (name ++ ": " ++ if ok then "ok" else "FAILED")) results
  unless (null args) $ putStrLn ("arguments: " ++ show args)
  unless (all snd results && "fail" `notElem` args) exitFailure
