module MissingStrictFields where

data Point = Point { px :: !Int, py :: !Int, label :: String }

data Pair = Pair !Int Bool

a :: Point
a = Point { px = 1 }

b :: Point
b = Point {}

c :: Pair
c = Pair {}
