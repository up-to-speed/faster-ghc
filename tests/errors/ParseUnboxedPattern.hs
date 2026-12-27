{-# LANGUAGE MagicHash #-}
module ParseUnboxedPattern where

import GHC.Exts

f y = case y of
  "a"# -> True
  _ -> False

g :: Double# -> Float# -> Int
g 0.0## _ = 0
g _ -1.5# = 1
g _ _ = 2
