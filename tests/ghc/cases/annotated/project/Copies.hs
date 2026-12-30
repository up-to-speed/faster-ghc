{-# OPTIONS_GHC -O2 #-}
-- The same with types of another module.
module Copies where

import Copied

count :: Never -> Usual -> Int -> Int
count (Never a b) (Usual c d) 0 = a + b + c + d
count (Never a b) (Usual c d) n = count (Never c b) (Usual a d) (n - 1)

list :: Always -> Int -> [Int]
list (Always a b) 0 = [a, b]
list x@(Always a b) n
  | even n = list (Always b (a + n)) (n - 1)
  | n > 100 = list (Always 1 b) (n - 7)
  | n > 90 = list (Always a 2) (n - 6)
  | n > 80 = list (Always n 3) (n - 5)
  | n > 70 = a : list x (n - 4)
  | otherwise = b : list (Always (a * b) (a - b)) (n - 3)
