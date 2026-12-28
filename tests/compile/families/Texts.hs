{-# LANGUAGE DataKinds, ImplicitParams #-}
-- GHC makes the texts of names, of implicit parameters and of C functions while it parses, and those of other type-level strings when something first looks at them.
-- The constants for the type of `Words` in the object file stand in the order of these texts.
module Texts where

import GHC.TypeLits

newtype L (t :: Symbol) = L Int

data Words = Words (L "zebra") (L "none") (L "strlen") (L "middle") (L "alpha") (L "low")

alpha :: Int
alpha = 1

one :: (?middle :: Int) => Int
one = 3

foreign import ccall "strlen" other :: Int -> Int

zebra :: Int
zebra = let ?low = 4 in 2
