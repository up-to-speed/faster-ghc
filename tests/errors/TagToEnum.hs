{-# LANGUAGE MagicHash #-}
module TagToEnum where

import GHC.Exts

a = tagToEnum# 1#

b :: Int
b = tagToEnum# 1#

c = tagToEnum#

d :: Bool
d = tagToEnum# 0#
