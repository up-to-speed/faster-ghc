{-# LANGUAGE MagicHash, UnboxedTuples, TemplateHaskell #-}
-- | `tagToEnum#` mentions all constructors of its type, and an unboxed pair none.
module Tags where

import GHC.Exts
import Black
import Blue
import Green
import Red
import White

unit :: ()
unit = $(case twoReds (blueKind (tagToEnum# (3# ># 2#))) of { (# a, b #) -> greenOf a (whiteOf b black) })
