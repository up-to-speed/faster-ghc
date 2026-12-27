{-# LANGUAGE PatternSynonyms #-}
module ParseOtherBuilder2 where

pattern a :> b <- (a, b) where
  a :> b = (a, b)
  a :< b = (b, a)
