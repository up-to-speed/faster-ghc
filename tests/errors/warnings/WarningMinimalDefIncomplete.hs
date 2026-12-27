module WarningMinimalDefIncomplete where

class Eq' a where
  eq, neq :: a -> a -> Bool
  eq x y = not (neq x y)
  neq x y = not (eq x y)
  {-# MINIMAL eq #-}

class Shape a where
  area :: a -> Double
  name :: a -> String
  name _ = "shape"
  {-# MINIMAL name #-}
