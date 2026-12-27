module Shape (Shape (..), area, shapes) where

data Shape = Circle Double | Square Double deriving (Eq, Show)

area :: Shape -> Double
area (Circle r) = 3 * r * r
area (Square a) = a * a

shapes :: [Shape]
shapes = [Circle 1, Square 2, Circle 3]
