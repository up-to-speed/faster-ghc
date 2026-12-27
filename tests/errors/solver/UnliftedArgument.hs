{-# LANGUAGE MagicHash, UnboxedTuples #-}

module UnliftedArgument where

import GHC.Exts

f :: Array# Int -> Int
f x = id x

g :: (# #) -> Int
g x = id x

h :: Int# -> Int
h x = id x
