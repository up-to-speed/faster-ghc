{-# LANGUAGE MagicHash, UnboxedTuples #-}
module Levity where

import GHC.Exts

boxed :: Int
boxed = 3#

listed = [1#, 2#]

applied :: Int
applied = id 3#

added :: Int# -> Int
added x = x + 1

pair :: (# Int, Int #) -> (Int, Int)
pair t = t
