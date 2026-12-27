{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE RankNTypes #-}
-- | Inlines what Shapes exports.
module Callers (nearest, outline, total, run, Act(..), walk) where

import Shapes

nearest :: [Side] -> [Place]
nearest sides = zipWith place sides [1 ..]

outline :: Int -> String
outline n = case corners n of
  (a, b, c) -> show a ++ show b ++ show c ++ show (fst (frame n 2)) ++ show (snd (snd (frame 3 n)))

total :: [Crate] -> Pile Crate Crate -> Int
total cs p = weigh cs + weigh (scale 2 p) + length (heap (Crate 1) cs)

run :: Int -> [Int]
run n = map (chain [n, 3, 4]) [1 .. n] <+> [chain [] n]

newtype Act a = Act (forall f. Applicative f => f a)

-- The first round of the demand analysis sees only `halt` use the dictionary, the last one also somebody that it knows nothing about.
walk :: Int -> [Int] -> Act Int
walk n xs =
  let k = slow n
  in Act (case xs of
       [] -> halt k
       x : rest -> case walk (k + x) rest of Act more -> more)

slow :: Int -> Int
slow n = length (show n)
{-# NOINLINE slow #-}
