{-# LANGUAGE PatternSynonyms #-}
module PatternSynonymCycle where

pattern R x <- (S x)
pattern S x <- (R x)
