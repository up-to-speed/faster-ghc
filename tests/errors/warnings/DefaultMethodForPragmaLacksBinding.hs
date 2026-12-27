module DefaultMethodForPragmaLacksBinding where

class Shape a where
  area :: a -> Double
  {-# INLINE area #-}
