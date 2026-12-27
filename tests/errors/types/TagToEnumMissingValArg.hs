{-# LANGUAGE MagicHash #-}

module TagToEnumMissingValArg where

import GHC.Exts

f :: Int# -> Bool
f = tagToEnum#
