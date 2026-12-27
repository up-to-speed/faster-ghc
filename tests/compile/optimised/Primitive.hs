{-# OPTIONS_GHC -O1 #-}
{-# LANGUAGE MagicHash, UnboxedTuples, BangPatterns, UnliftedNewtypes, KindSignatures, DataKinds, ScopedTypeVariables #-}
-- | Primitive operations as functions, big numbers, and arguments that nobody uses.
module Primitive (keep, handler, masked, ignored, big, bits, powers, ratio, Handle'(..), spin) where

import Control.Exception (SomeException, evaluate, try)
import Data.Bits
import GHC.Exts
import GHC.IO (IO(..), unsafePerformIO)
import GHC.Num.Integer
import GHC.Num.Natural

keep :: forall a b. a -> (State# RealWorld -> (# State# RealWorld, b #)) -> State# RealWorld -> (# State# RealWorld, b #)
keep x f = \s -> keepAlive# x s (\s1 -> twice s1 (\s2 -> f s2))
  where
    twice :: State# RealWorld -> (State# RealWorld -> (# State# RealWorld, b #)) -> (# State# RealWorld, b #)
    twice = keepAlive# f

handler :: IO a -> (SomeException -> IO a) -> IO a
handler (IO a) h = IO (catch# a (\e s -> case h e of IO b -> maskAsyncExceptions# b s))

masked :: Bool -> IO Int -> IO Int
masked on (IO a) = IO (if on then maskUninterruptible# a else unmaskAsyncExceptions# a)
{-# NOINLINE masked #-}

ignored :: Int -> (Array# Int -> Int -> Int) -> Int
ignored n f = case newArray# 3# n realWorld# of (# s, m #) -> case unsafeFreezeArray# m s of (# _, a #) -> pick (n > 3) a
  where pick c a | c = 0 | n < 0 = pick True (error "Primitive.ignored") | otherwise = f a n
{-# NOINLINE ignored #-}

big :: Integer -> Integer -> (Integer, Bool)
big a b | a >= 2 ^ (70 :: Int) = (a `div` (b + 1), a <= b)
        | b == 0 = (gcd a 12345678901234567890123, True)
        | otherwise = big (a * a + 1) (b - 1)

bits :: Natural -> [Int]
bits n = [i | i <- [0 .. I# (word2Int# (naturalLog2# n))], testBit n i]

powers :: Integer -> [Word]
powers n = takeWhile (> 0) (map (integerLog2 . (n ^)) [1 :: Int ..])

ratio :: Int -> Double
ratio n = fromRational (toRational n / 3) * 0.1 + realToFrac (fromIntegral n * 1.5 :: Float)

data Handle' = Open {-# UNPACK #-} !Int !Bool | Closed { reason :: String } deriving (Show, Eq, Ord)

spin :: Handle' -> Either SomeException Int
spin h = unsafePerformIO (try (evaluate (go 0 h)))
  where go !n (Open k b) | n > k = if b then n else go (n - k) (Closed "spin") | otherwise = go (n + 1) (Open (k - 1) (not b))
        go n c@Closed{} = errorWithoutStackTrace (reason c ++ show n)
