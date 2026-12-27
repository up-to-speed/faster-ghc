-- flags: -Wall
{-# LANGUAGE MagicHash #-}

module UnbangedStrictPatterns where

import GHC.Exts

f :: Int -> Int
f n = I# (x +# 1#)
  where
    (I# x) = n
