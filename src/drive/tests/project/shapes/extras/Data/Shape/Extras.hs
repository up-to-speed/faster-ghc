{-# LANGUAGE NoFieldSelectors #-}
module Data.Shape.Extras (square, report, Box (..), width) where

import Data.Shape

square :: Double -> Shape
square w = Rectangle w w

report :: [Shape] -> String
report shapes = unlines [show s ++ ": " ++ show (area s) | s <- shapes]

data Box = Box { width :: Int, height :: Int }

-- | Not the field: that isn't a function in this module.
width :: Int
width = 7
