module UnsatisfiedMinimalDef where

class Shape a where
  area, edge :: a -> Double
  edge = area
  name :: a -> String

data Square = Square

instance Shape Square where
  edge _ = 4

instance Show Square

instance Num Square where
  fromInteger _ = Square
