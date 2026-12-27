module HoleShadowed where

import Prelude hiding (lines)

lines :: String -> [String]
lines s = _words s
  where
    map = 'c'
    unwords = "x"
