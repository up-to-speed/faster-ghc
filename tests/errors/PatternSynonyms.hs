{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
module PatternSynonyms where

pattern A x = (x, _)

pattern B x y <- (x, y)

pattern C x <- (id -> x) where
  C x = x + True

pattern F :: Int -> Bool
pattern F x = Just x

pattern G x = (id -> x)

pattern H x = ~(Just x)

b = B 1 2
