-- flags: -Weverything
module WarnEverything where

import Data.List (sort, nub)
import qualified Data.Map as M

data Point = Point { px :: !Int, py :: Int } deriving (Show, Eq)

class Area a where
  area :: a -> Int
  area _ = 0
  size :: a -> Int

instance Area Point where
  area p = px p * py p

newtype Id = Id Int deriving newtype Num

sorted xs = sort (nub xs)

go :: (Eq a, Ord a) => a -> [a] -> M.Map a Int
go x ys = M.fromList [(y, 1) | y <- ys, y == x]

data Sum = A { one :: Int } | B

partial :: [Int] -> Int
partial xs = head xs
