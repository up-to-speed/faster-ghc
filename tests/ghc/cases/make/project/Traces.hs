module Main where

import Traced

main :: IO ()
main = mapM_ putStrLn traced
