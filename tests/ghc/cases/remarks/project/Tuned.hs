module Tuned where

data Pair a = Pair a a

instance Eq a => Eq (Pair a) where
    Pair a b == Pair c d = a == c && b == d

instance Ord a => Ord (Pair a) where
    compare (Pair a b) (Pair c d) = compare a c <> compare b d

largest :: [Pair Double] -> Pair Double
largest = maximum
