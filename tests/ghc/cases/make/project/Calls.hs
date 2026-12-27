module Main where

import Called

main :: IO ()
main = mapM_ putStrLn (here : called)
