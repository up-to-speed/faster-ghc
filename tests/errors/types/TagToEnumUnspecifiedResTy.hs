{-# LANGUAGE MagicHash #-}

module TagToEnumUnspecifiedResTy where

import GHC.Exts

f x = tagToEnum# x
