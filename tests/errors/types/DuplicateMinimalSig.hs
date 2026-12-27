module DuplicateMinimalSig where

class C a where
  f, g :: a
  f = g
  g = f
  {-# MINIMAL f | g #-}
  {-# MINIMAL f #-}
