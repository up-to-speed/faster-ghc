#!/usr/bin/env cabal
{- cabal:
build-depends: base, containers >= 0.6 && < 0.8
default-extensions: LambdaCase
                    TupleSections
ghc-options: -Wall "-with-rtsopts=-N -T"
-}
{- project:
optimization: False
package containers
  ghc-options: -v0
-}
module Main where

main :: IO ()
main = putStrLn "hello"
