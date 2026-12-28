module Main (main) where

import Shapes (area)
import System.Environment (getArgs)

main :: IO ()
main = do
    args <- getArgs
    print (sum [area n 2 | n <- [1 .. 1000]], args)
