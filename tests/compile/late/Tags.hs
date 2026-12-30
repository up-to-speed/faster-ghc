{-# LANGUAGE BangPatterns, MagicHash #-}
{-# OPTIONS_GHC -O1 #-}
-- | Where the optimizer replaces `dataToTag# x` in a `case` with `x`, it makes up variables for the fields of the constructor. They get their numbers when something looks at
-- them, and never if another `case` swallows the pattern.
module Tags (T (..), swallowed, waiting, looked) where

import GHC.Exts (Int (..), dataToTag#)

data T = A Int | B Int Int | C Int Int Int | D

tag :: T -> Int
tag !x = I# (dataToTag# x)
{-# INLINE tag #-}

-- The outer `case` has the constructor `C` already.
swallowed :: T -> Int -> (Int -> Bool) -> [Bool]
swallowed t k p = case t of
  C a b c -> [p a, p (b + k), p c]
  _ -> case tag t of
    2 -> [p (k * 2)]
    1 -> [p k]
    _ -> [p (k * 3), p 6]

-- The variables wait for the next round, and other names come first.
waiting :: T -> Int -> (Int -> Bool) -> (Bool, Maybe (Bool, Bool))
waiting t k p = (r, s)
  where
    r = case tag t of { 1 -> p k; _ -> p (k + 1) }
    s = Just (p (k + 2), p (k + 3))

-- Another turn of the simplifier looks at the pattern in the same round.
looked :: T -> [Int] -> (Int -> Bool) -> [Bool]
looked t xs p = map (\x -> is x && p (x * 2)) (filter is xs)
  where is x = case tag t of { 1 -> p x; 2 -> p (x + 1); _ -> True }
