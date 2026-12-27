module Shape where

import Point

data Shape = Box Point Point | Dot Point

shapes :: [Shape]
shapes = [Box (Point 0 0) (Point 3 4), Dot (Point 1 1)]

area :: Shape -> Int
area (Box a b) = abs (x a - x b) * abs (y a - y b)
area (Dot _) = 0
