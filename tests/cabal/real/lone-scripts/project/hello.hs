#!/usr/bin/env cabal
{- cabal:
build-depends: base, containers >= 0.6 && < 0.8
default-extensions: LambdaCase
ghc-options: -Wall
-}
{- project:
optimization: False
-}
module Main (main) where

import qualified Data.Map as Map
import System.Environment (getArgs)

main :: IO ()
main = getArgs >>= \case
  [] -> putStrLn "nothing"
  names -> print (Map.toList (Map.fromListWith (+) [(n, 1 :: Int) | n <- names]))
