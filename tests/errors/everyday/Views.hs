{-# LANGUAGE ViewPatterns, NumericUnderscores, NegativeLiterals, OverloadedLists, BinaryLiterals #-}
module Views where

import qualified Data.Map as Map
import qualified Data.Set as Set

a :: Map.Map Int String
a = [(1, "a"), (2, 'b')]

b :: Set.Set Int
b = [1, "2"]

c :: Int -> Int
c (subtract 1 -> 0) = 1
c (show -> 3) = 2
c _ = 0

d :: Int
d = abs -1 + 1_000 + 0b12

e = length [1, 2]
