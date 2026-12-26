{-# LANGUAGE TemplateHaskell #-}
module Data.Shape.Embedded (embedded, greeted) where

import Data.Shape.Greeting (greeting)
import Language.Haskell.TH (runIO, stringE)
import Language.Haskell.TH.Syntax (addDependentFile)

-- | The names, read when this module is compiled.
embedded :: String
embedded = $(addDependentFile "data/names.txt" >> runIO (readFile "data/names.txt") >>= stringE)

greeted :: String
greeted = $(stringE (greeting 2))
