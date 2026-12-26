{-# LANGUAGE ForeignFunctionInterface #-}
module Data.Shape.Internal (Shape (..), area) where

foreign import ccall unsafe "shape_circle" circle :: Double -> Double

data Shape
  = Circle Double
  | Rectangle Double Double
  deriving (Eq, Show)

area :: Shape -> Double
area = \case
  Circle r -> circle r
  Rectangle w h -> w * h
