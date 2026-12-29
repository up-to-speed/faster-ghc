module LayoutGuard where

f :: Int -> Int
f x
  | x > 3 -> 1
  | otherwise -> 2
