{-# LANGUAGE PatternSynonyms #-}
module ParseSignatureBuilder where

pattern Pair a b <- (a, b) where
  Pair a b = pair a b
  pair x y = (x, y)
