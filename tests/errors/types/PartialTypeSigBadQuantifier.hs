{-# LANGUAGE PartialTypeSignatures #-}

module PartialTypeSigBadQuantifier where

f :: Num a => a -> a
f x = g x
  where
    g :: forall b. Num b => _ -> b
    g y = x + y
