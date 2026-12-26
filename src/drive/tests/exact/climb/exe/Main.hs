module Main (main) where

import Climb (report)

main :: IO ()
main = mapM_ putStrLn report
