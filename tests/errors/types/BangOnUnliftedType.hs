-- flags: -Wredundant-strictness-flags
{-# LANGUAGE MagicHash #-}

module BangOnUnliftedType where

import GHC.Exts

data T = MkT !Int#
