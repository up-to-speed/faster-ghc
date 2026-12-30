{-# LANGUAGE NPlusKPatterns, ScopedTypeVariables #-}
-- | With a signature the left side of an equation is always a pattern, even if it looks like the definition of an operator.
module NPlusK where

import Prelude hiding ((+))
import qualified Prelude as P

a + 2 :: Int = 5

b + 1 : (cs :: [Int]) :: [Int] = [5, 6]

(d + 3) :: Integer = 9

n + 1 = n P.+ (1 :: Int)

g :: [Int]
g = 7 + 2 where h + 2 | x : _ <- [h :: Int] = [x, 2 :: Int]

f :: Int -> Int
f (n + 3) = let m + 1 :: Int = n in m
f n = go n
  where
    go (k + 1) | i + 1 :: Int <- k = i
    go k = k
