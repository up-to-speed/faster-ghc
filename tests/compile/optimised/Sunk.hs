{-# LANGUAGE MagicHash #-}
{-# OPTIONS_GHC -fcmm-sink -fcmm-elim-common-blocks -fspec-constr -fno-omit-interface-pragmas #-}
-- | Single passes without the rest of @-O@.
module Sunk (Token(..), scan, state, far) where

import Data.Char (isAlpha, isDigit, isSpace, ord)
import Data.Word (Word8)
import GHC.Exts (Int#, Word#, int2Word#, plusWord#, (+#))

data Token = Word !Int !Int | Number !Int !Int | Sign !Char | End deriving (Show, Eq)

scan :: String -> [Token]
scan = go 0 where
  go n [] = n `seq` [End]
  go n s@(c : r)
    | isSpace c = go (n + 1) r
    | isAlpha c = let (a, b) = span isAlpha s; m = n + length a in Word n m : go m b
    | isDigit c = number n 0 n s
    | otherwise = Sign c : go (n + 1) r
  number from acc at (c : r) | isDigit c = number from (acc * 10 + ord c - ord '0') (at + 1) r
  number from acc at r = Number from acc : go at r

state :: Word8 -> Int -> Int -> (Int, Int, Int)
state b x y = case b of
  0 -> (x + 1, y, x * y)
  1 -> (x + 1, y, x * y)
  7 -> let z = x * 3 + y in if z > 10 then (z, z - 1, z + 1) else (x, z, y)
  200 -> (y, x, fromIntegral b)
  _ | x > y -> state (b - 1) (x - y) y
    | otherwise -> state (b `div` 2) y (x + 1)

-- | The two distances from @x@ are more than an 'Int' holds.
far :: Int# -> Word#
far x = case int2Word# (x +# 9000000000000000000#) of y -> plusWord# y 9000000000000000000##
