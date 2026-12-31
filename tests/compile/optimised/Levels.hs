{-# OPTIONS_GHC -O #-}
-- | 'third' is 'first' once more. Between them comes a function with fewer local loops, which begins in the same way. GHC takes the variables of the two for different ones,
-- because it counts the binders around them from the outside. That is why it finds 'first' again in spite of the @let@s.
module Levels (first, second, third) where

first :: Int -> [Int] -> [Int]
first n xs = one xs
  where
    {-# NOINLINE one #-}
    {-# NOINLINE two #-}
    {-# NOINLINE three #-}
    one [] = []
    one (y : ys) = let z = y * n in z : z : two ys
    two [] = []
    two (y : ys) = let z = y * n in z : z : three ys
    three [] = []
    three (y : ys) = let z = y * n in z : z : one ys

second :: Int -> [Int] -> [Int]
second n xs = one xs
  where
    {-# NOINLINE one #-}
    {-# NOINLINE two #-}
    one [] = []
    one (y : ys) = let z = y * n in z : z : two ys
    two [] = []
    two (y : ys) = let z = y * n in z : z : one ys

third :: Int -> [Int] -> [Int]
third n xs = one xs
  where
    {-# NOINLINE one #-}
    {-# NOINLINE two #-}
    {-# NOINLINE three #-}
    one [] = []
    one (y : ys) = let z = y * n in z : z : two ys
    two [] = []
    two (y : ys) = let z = y * n in z : z : three ys
    three [] = []
    three (y : ys) = let z = y * n in z : z : one ys
