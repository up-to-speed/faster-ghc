module Main (main) where

import Words

main :: IO ()
main = putStrLn (greeting ++ shout ", all")
