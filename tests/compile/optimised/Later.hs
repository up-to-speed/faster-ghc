{-# OPTIONS_GHC -O2 -flate-specialise -flate-dmd-anal -fspecialise-aggressively -fpolymorphic-specialisation -fcatch-nonexhaustive-cases -firrefutable-tuples #-}
{-# OPTIONS_GHC -funfolding-use-threshold=200 -funfolding-creation-threshold=1000 -funfolding-dict-discount=50 -funfolding-fun-discount=80 #-}
{-# LANGUAGE BangPatterns, ScopedTypeVariables #-}
-- | Passes and limits that @-O2@ doesn't have or sets otherwise.
module Later (reports, polymorphic, Shape(..), corners, swapAll, lazily, thresholds) where

import Streams

reports :: [Bool] -> [Either Int Bool] -> String
reports bs xs = report "bools" bs ++ report "both" xs

polymorphic :: forall a. (Weighted a, Show a) => Int -> [a] -> Either String [[a]]
polymorphic n xs | n > 3 = largest [[xs], [xs, xs]] | otherwise = polymorphic (n + total [xs]) xs

data Shape = Dot | Line Int Int | Area { width, height :: Int } | Many [Shape] deriving (Show, Eq)

corners :: Shape -> Int
corners s = case s of
  Many l -> sum (map corners l)
  _ -> case s of { Dot -> 1; Line a b -> if a == b then 1 else 2; Area w h -> min 4 (w * h) }

swapAll :: [(a, (b, Int))] -> [((b, Int), a)]
swapAll l = [(p, a) | (a, p@(_, n)) <- l, n > 0]

lazily :: (Int, Int) -> Bool -> Int
lazily (a, b) c = if c then 0 else a + b

thresholds :: Int -> [Int] -> Int
thresholds k = go 0 where { go !n (x : y : r) | x > k = go (n + step x y) r | otherwise = go (n - step y x) (y : r); go n r = n + length r }

step :: Int -> Int -> Int
step a b | a > 10 * b = a `div` (b + 1) | even a = step (a `quot` 2) (b + 1) | otherwise = max a b * 3 - min a b
