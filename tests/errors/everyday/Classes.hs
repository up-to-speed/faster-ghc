module Classes where

class Shape a where
  area :: a -> Double
  name :: a -> String
  name _ = "shape"
  {-# MINIMAL area #-}

data Square = Square Double
data Circle = Circle Double

instance Shape Square where
  area (Square s) = s * s
  perimeter (Square s) = 4 * s

instance Shape Circle where
  aera (Circle r) = 3 * r * r

instance Shapes Int where
  area = fromIntegral

instance Show Square where
  show = "square"
  shw _ = ""
