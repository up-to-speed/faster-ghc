module Main where

import GHC.Paths (libdir)
import Own (answer)

main :: IO ()
main = print (null libdir, answer)
