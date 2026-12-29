{-# LANGUAGE ScopedTypeVariables #-}
module ScopeOrder where

outer :: [a] -> Int
outer xs = go xs
  where
    go :: [a] -> Int
    go ys = length (ys ++ xs)

guarded :: Int -> Int
guarded n
  | m > 3 = 1
  | otherwise = k
  where m = n

inside :: Int -> Int
inside n = case n of
  0 -> m
  m -> m

comprehension :: [Int]
comprehension = [x + y | x <- [1 .. y], y <- [1, 2]]

shadow :: Int -> Int
shadow x = let f x = x + y in f 3

lambda :: Int -> Int
lambda = \x -> x + z
