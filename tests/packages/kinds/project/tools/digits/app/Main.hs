-- | Called as GHC calls the program after @-pgmF@.
module Main (main) where

import Digits
import System.Environment

main :: IO ()
main = do
  name : from : to : more <- getArgs
  text <- readFile from
  writeFile to ("{-# LINE 1 \"" ++ name ++ "\" #-}\n" ++ digits (if more == ["seven"] then '7' else '4') text)
