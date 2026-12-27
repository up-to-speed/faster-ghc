-- flags: -Wredundant-bang-patterns
module RedundantBangPatterns where

f :: Int -> Int
f !x = case x of
  !y -> y + 1
