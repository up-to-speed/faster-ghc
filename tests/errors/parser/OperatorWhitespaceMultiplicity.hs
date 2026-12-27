module OperatorWhitespaceMultiplicity where

f :: Int -> Int -> Int
f a b = a %b
  where
    (%) = mod
