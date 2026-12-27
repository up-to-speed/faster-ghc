module HoleClass where

class Shape s where
  area :: s -> Double
  scale :: Double -> s -> s
  double :: s -> s
  double s = _ s
