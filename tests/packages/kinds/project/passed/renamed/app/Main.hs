module Main (main) where

import One (low)
import Renamed

main :: IO ()
main = putStrLn (shout title ++ show (low, sizes))
