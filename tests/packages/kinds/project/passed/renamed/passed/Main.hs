module Main (main) where

import High.Other
import Renamed
import Renamed.One

main :: IO ()
main = putStrLn (title ++ show (low, other, sizes))
