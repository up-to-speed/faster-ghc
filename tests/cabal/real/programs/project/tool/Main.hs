module Main where

import Data.List.Split (splitOn)
import Paths_tool (getDataFileName)

main :: IO ()
main = getDataFileName "words.txt" >>= readFile >>= mapM_ print . splitOn ", "
