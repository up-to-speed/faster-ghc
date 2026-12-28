module Main (main) where

import Hooked (word)

main :: IO ()
main = putStrLn ("The hook says " ++ word)
