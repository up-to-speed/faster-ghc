{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE BangPatterns, GADTs, RankNTypes #-}
-- | Uses the overloaded and the fused functions of `Streams`: copies for known dictionaries, rules, and unfoldings with patterns.
module Consumers (squares, pairs, table, numbers, heavy, weights, swap3, counts, updated, Found(..), firstTwo) where

import qualified Data.Map.Strict as Map
import Streams

squares :: Int -> Int
squares n = sfoldl (+) 0 (smap (\x -> x * x) (sfilter odd (supto 1 n)))

pairs :: [Int] -> [(Int, Char)]
pairs xs = szip (smap (+ 1) xs) (sfilter (/= ' ') "a quick brown fox")

table :: Int -> Array Int
table n = mapA (* 3) (generateA n (\i -> i * i - 1))

numbers :: [Either Bool Int] -> Maybe (Array Int)
numbers xs = traverseA (either (const Nothing) Just) (fromListA xs)

heavy :: [[Int]] -> Either String [Int]
heavy = largest

weights :: Maybe (Either Int [Bool]) -> Maybe (Either Int [Bool], Int)
weights = weigh

swap3 :: Array (Array Int) -> Int
swap3 v = sumA (mapA sumA v) + total [size v, 3]

counts :: [Either Int Bool] -> Map.Map (Either Int Bool) Int
counts = go Map.empty where { go !m [] = m; go m (x : xs) = go (Map.insertWith (+) x 1 m) xs }

data Found a m = Missing | Found !a m

instance Functor (Found a) where
  fmap _ Missing = Missing
  fmap f (Found a m) = Found a (f m)

updated :: Either Int Char -> Map.Map (Either Int Char) v -> Maybe (v, Map.Map (Either Int Char) v)
updated k m = case Map.alterF (maybe Missing (\v -> Found v Nothing)) k m of
  Missing -> updated (either (Right . toEnum) (Left . (+ 1) . fromEnum) k) m
  Found v rest -> Just (v, rest)

firstTwo :: (forall s. s -> Step s a -> r) -> Stream a -> Maybe r
firstTwo use (Stream next s _) = case next s of { Yield _ s' -> Just (use s' (next s')); Skip s' -> Just (use s (next s')); Done -> Nothing }
