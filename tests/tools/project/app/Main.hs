module Main (main) where

import Sizes

main :: IO ()
main = putStrLn ("ints have " ++ show sizeOfInt ++ " bytes, up to " ++ show limit)
