{-# LANGUAGE TypeData, MagicHash #-}

module TagToEnumResTyTypeData where

import GHC.Exts

type data T = A | B

f :: Int# -> T
f x = tagToEnum# x
