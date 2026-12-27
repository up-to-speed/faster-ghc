module Main (main) where

import A.Inner (inner)
import Side

main :: IO ()
main = print (inner + side)
