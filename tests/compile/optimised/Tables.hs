{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE BangPatterns #-}
-- | A table that is filled as it is used, and the function that fills it: they refer to each other. Local functions inside of such a group that are lifted out of it get the table as an argument, but not
-- the functions of the group.
module Tables (table, ways, paths, primes, sieve, Tree(..), labels) where

table :: [Int]
table = map step [0 .. 100]

step :: Int -> Int
step n = walk 10 0
  where
    walk :: Int -> Int -> Int
    walk 0 acc = acc + n
    walk k acc = walk (k - 1) (acc + table !! ((n + k) `mod` 7) `mod` k)
{-# NOINLINE step #-}

ways :: [[Integer]]
ways = [[count i j | j <- [0 .. 20]] | i <- [0 .. 20]]

count :: Int -> Int -> Integer
count 0 _ = 1
count i j = go j 0
  where
    go !k !acc
      | k < 0 = acc
      | even k = go (k - 1) (acc + ways !! (i - 1) !! k)
      | otherwise = go (k - 2) (acc + other k)
    other k = if k > i then toInteger j else ways !! (i - 1) !! (k - 1)
{-# NOINLINE count #-}

-- The group has functions only: what is inside of them isn't lifted if it calls one of them.
paths :: Int -> [Int] -> [[Int]]
paths _ [] = [[]]
paths n (x : xs) = go (longer n xs)
  where
    go [] = []
    go (p : ps) | length p > n = (x : p) : go ps
                | otherwise = go (paths (n - 1) p ++ ps)

longer :: Int -> [Int] -> [[Int]]
longer n xs = go n
  where
    go 0 = paths n xs
    go k = map (k :) (go (k - 1))

primes :: [Int]
primes = 2 : filter isPrime [3, 5 ..]

isPrime :: Int -> Bool
isPrime n = go primes
  where
    go (p : ps) = p * p > n || (n `rem` p /= 0 && go ps)
    go [] = True

sieve :: Int -> [Int]
sieve m = takeWhile (< m) primes

data Tree = Leaf | Node Tree Int Tree

labels :: Tree -> ([Int], Int)
labels t = (reverse (snd (walk t (0, []))), limit)
  where
    walk Leaf s = s
    walk (Node l x r) s = walk r (visit x (walk l s))
    visit x (n, xs) | n > limit = (n, xs)
                    | otherwise = (n + 1, x * n : xs)

limit :: Int
limit = length (fst (labels (Node Leaf 1 Leaf))) + 100
{-# NOINLINE limit #-}
