{-# OPTIONS_GHC -O2 -fstatic-argument-transformation -fpedantic-bottoms -fexcess-precision #-}
{-# LANGUAGE BangPatterns, GADTs, RankNTypes, ScopedTypeVariables #-}
-- | Recursive functions whose arguments stay the same, functions that fail before their last argument, and arithmetic with exact fractions.
module Steady (untilStable, foldlWith, zipKeep, evens, nested, Same(..), casts, early, pick, constants, scaled) where

import Data.Coerce

untilStable :: forall a. Eq a => (a -> a) -> (a -> Bool) -> a -> a
untilStable f stop x | stop x || x == y = x | otherwise = untilStable f stop y where y = f x

foldlWith :: (Int -> b -> a -> b) -> Int -> b -> [a] -> b
foldlWith _ _ !acc [] = acc
foldlWith f k acc (x : xs) = foldlWith f k (f k acc x) xs

zipKeep :: (a -> b -> c) -> a -> b -> [(Maybe a, Maybe b)] -> [c]
zipKeep f a b = go where { go [] = []; go ((x, y) : r) = f (maybe a id x) (maybe b id y) : zipKeep f a b r }

evens, odds :: (Int -> Bool) -> [Int] -> [Int] -> [Int]
evens p seen (x : xs) | p x = x : odds p seen xs
evens p seen xs = drop (length seen) (odds p (0 : seen) xs)
odds _ _ [] = []
odds p seen (_ : xs) = evens p seen xs

nested :: Int -> Int -> [Int] -> Int
nested a b = go a b 0
  where
    go !x !y !n [] = x + y + n
    go x y n (z : zs) = go x y (inner x y z n) zs
    inner p q r n | r <= 0 = n | otherwise = inner p q (r - 1) (n + p * q + a)

data Same a b where Same :: Same a a

casts :: Same a b -> (b -> Int) -> (Int -> a -> a) -> Int -> a -> Int
casts Same use next = go where { go 0 x = use x; go n x = go (n - 1) (next n x) }

early :: Bool -> Int -> Int -> Int
early b = case b of { True -> \x y -> x + y; False -> error "early" }

pick :: Maybe Int -> Int -> Int
pick m = case m of { Just n | n > 3 -> \k -> k * n; Nothing -> negate }

constants :: Double -> [Double]
constants x = [0.1 + 0.2, 1.0e-3 * 7, x * (3.3 - 1.1), 2 / 3, fromIntegral (3 :: Int) * 0.1]

scaled :: Float -> Float
scaled x = realToFrac (0.7 + 0.1 :: Double) * x + 16777217

newtype Meters = Meters Double

_unused :: [Meters] -> [Double]
_unused = coerce
