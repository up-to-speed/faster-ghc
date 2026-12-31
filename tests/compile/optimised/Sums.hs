{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE MagicHash, UnboxedSums, UnboxedTuples #-}
-- | Sums that are built again in an alternative that takes another one apart: fields of other kinds of registers are cast on both ways.
module Sums (Step (..), more, both, total, choice, rounded, after) where

import GHC.Exts

newtype Step a = Step (Int# -> (# Int | (# a, Int#, Double# #) #))

more :: (a -> b) -> Step a -> Step b
more f (Step g) = Step (\i -> case g i of
    (# e | #) -> (# e | #)
    (# | (# a, n, d #) #) -> (# | (# f a, n, d #) #))

both :: Step (a -> b) -> Step a -> Step b
both (Step f) (Step g) = Step (\i -> case f i of
    (# e | #) -> (# e | #)
    (# | (# h, n, _ #) #) -> case g n of
        (# e | #) -> (# e | #)
        (# | (# a, m, d #) #) -> (# | (# h a, m, d #) #))

total :: Step Int -> Int -> Int
total (Step f) (I# from) = go from * 2
  where
    go i = case f i of
        (# e | #) -> e
        (# | (# a, n, _ #) #) -> a + go n

choice :: Step a -> Step a -> Step a
choice (Step f) (Step g) = Step (\i -> case f i of
    (# _ | #) -> g i
    (# | r #) -> (# | r #))

-- | Nothing is worked out between the two sums.
rounded :: Step a -> Step a
rounded (Step f) = Step (\i -> case f i of
    (# e | #) -> (# e | #)
    (# | (# a, n, _ #) #) -> (# | (# a, n, 1.0## #) #))

-- | The same after a function that comes from a loop
after :: Step Int -> Step a -> Step a
after g (Step f) = Step (\i -> case total g (I# i) of
    I# k -> case f k of
        (# e | #) -> (# e | #)
        (# | (# a, n, _ #) #) -> (# | (# a, n, 2.0## #) #))
