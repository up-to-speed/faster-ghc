module LayoutClass where

class Shape a
  area :: a -> Double

instance Shape Int
  area = fromIntegral
