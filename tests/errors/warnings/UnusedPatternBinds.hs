-- flags: -Wall
module UnusedPatternBinds where

f :: Int -> Int
f x = x
  where
    (_, _) = (x, x)
    Just _ = Just x
