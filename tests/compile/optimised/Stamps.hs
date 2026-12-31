{-# OPTIONS_GHC -O #-}
-- | Newtypes without parameters whose constructors nobody has to read. The
-- functions are too large to be inlined, so that others only work out how
-- large they are.
module Stamps (Stamp, Mark, swapped, marks) where

import Data.Coerce (coerce)

data Inner = Inner Int Int

-- | Looking at the constructors means reading this type, which nothing else names.
data Unused = Unused Int Int

type Only a b = a

newtype Stamp = Stamp (Only Inner Unused)

data Hidden = Hidden Int | Gone

data Idle = Idle Int | Resting

newtype Mark = Mark (Only Hidden Idle)

halves :: Int -> (Inner, Int)
halves n = (Inner n n, n)
{-# OPAQUE halves #-}

several :: Int -> Int -> Int -> [Int]
several a b c = [a, b, c]
{-# OPAQUE several #-}

swapped :: Int -> ([Int], Stamp)
swapped n = case coerce (halves n) of
  (s, m) ->
    ( several (m + 1) (m + 2) (m + 3) ++ several (n * 2) (n * 3) (n * 4)
        ++ several (m * n) (m - n) (n - m)
    , s
    )

hidden :: Int -> (Int, Hidden)
hidden n = (n, if n > 3 then Gone else Hidden n)
{-# OPAQUE hidden #-}

marks :: Int -> (Mark, [Int])
marks n = case coerce (hidden n) of
  (m, s) ->
    ( s
    , several (m + 1) (m + 2) (m + 3) ++ several (n * 2) (n * 3) (n * 4)
        ++ several (m * n) (m - n) (n - m)
    )
