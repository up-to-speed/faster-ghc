module HoleOperator where

f :: [Int] -> [Int] -> [Int]
f xs ys = xs `_with` ys

g :: Int -> Int
g = (`_op` 2)
