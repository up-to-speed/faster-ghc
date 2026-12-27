{-# LANGUAGE LambdaCase #-}
module DifferentArities where

f :: Int -> Int -> Int
f 0 = id
f x y = x + y
f _ _ = 1

g = \cases
  x y -> x
  x -> x

h :: Bool -> Int
h True = 1
h False x = 2
