module Sorted where
import Data.List (sortBy)
f :: [Int] -> [Int]
f m = sortBy compare m
