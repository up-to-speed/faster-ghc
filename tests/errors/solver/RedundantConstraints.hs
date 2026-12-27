-- flags: -Wredundant-constraints
module RedundantConstraints where

f :: (Eq a, Show a) => a -> String
f = show

g :: (Eq a, Ord a) => a -> a -> Bool
g x y = x == y && x < y
