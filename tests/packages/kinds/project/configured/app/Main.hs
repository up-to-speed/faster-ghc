module Main (main) where

import Configured (fromBuildInfo, size, word)

main :: IO ()
main = print (size, fromBuildInfo, word)
