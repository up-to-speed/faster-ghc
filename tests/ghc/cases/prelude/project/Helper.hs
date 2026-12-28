{-# LANGUAGE PackageImports #-}
module Helper (shout) where

import "base" Prelude
import Data.Char (toUpper)

shout :: String -> String
shout = map toUpper
