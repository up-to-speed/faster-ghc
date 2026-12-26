module Main where

import App (run)
import System.Environment (getArgs)

main :: IO ()
main = getArgs >>= run
