module Main (main) where

import Digits
import System.Environment

main :: IO ()
main = getArgs >>= go
  where
    go ["--version"] = putStrLn "Alex version 3.5.1, a stand-in"
    go args = do
      let to = head (drop 1 (dropWhile (/= "-o") args))
          from = last args
      text <- readFile from
      writeFile to (digits '2' text)
