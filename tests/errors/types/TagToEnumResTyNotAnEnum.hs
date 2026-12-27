{-# LANGUAGE MagicHash #-}

module TagToEnumResTyNotAnEnum where

import GHC.Exts

f :: Int# -> Maybe Int
f x = tagToEnum# x
