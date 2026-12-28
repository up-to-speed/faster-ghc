-- | Runs the program, which cabal puts on the PATH.
module Main (main) where

import System.Process

main :: IO ()
main = do
  said <- readProcess "show-counted" [] ""
  putStr said
  if said == "[7,77,222]\n" then putStrLn "right" else fail "wrong"
