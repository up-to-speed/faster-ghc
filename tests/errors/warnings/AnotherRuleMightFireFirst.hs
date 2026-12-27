{-# LANGUAGE MagicHash #-}

module AnotherRuleMightFireFirst where

import GHC.Exts

{-# RULES "there and back" forall x. int2Word# (word2Int# x) = x #-}
