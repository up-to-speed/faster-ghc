{-# LANGUAGE GHC2021, MagicHash, NegativeLiterals, NumericUnderscores, OverloadedStrings #-}
-- | Literals of all kinds in patterns.
module Literals where

import Data.Ratio (Ratio, (%))
import Data.String (IsString (..))
import Data.Word (Word8)
import GHC.Exts (Char#, Int#, Word#)

newtype Name = Name String deriving Eq
instance IsString Name where fromString = Name

numbers :: Int -> Integer -> Double -> Int
numbers 1 _ _ = 1
numbers 0x1 7 _ = 2
numbers _ 100_000_000_000_000_000_000 1.5 = 3
numbers -3 _ 2 = 4
numbers _ 7 1.50 = 5
numbers _ 7 15e-1 = 6

generic :: (Eq a, Num a) => a -> a -> Int
generic 1 2 = 1
generic (-1) 2 = 2
generic 1 _ = 3
generic (- 5) _ = 4
generic 1 2 = 5

fractions :: Ratio Int -> Float -> Int
fractions 0.5 1e3 = 1
fractions 0.25 1000 = 2
fractions r 1.0e3 | r == 1 % 2 = 3
fractions _ -0.5 = 4

words8 :: Word8 -> Char -> Int
words8 255 'a' = 1
words8 0xff '\97' = 2
words8 _ 'b' = 3

texts :: String -> Name -> Int
texts "" _ = 0
texts "ab" "x" = 1
texts ('a' : _) "y" = 2
texts ['a', 'b'] _ = 3
texts "\955x" "x" = 4
texts (_ : "c") _ = 5
texts "ab" "x" = 6

plain :: String -> Int
plain s = case s of
  "yes" -> 1
  'y' : 'e' : _ -> 2
  "yes" -> 3
  [] -> 4

unlifted :: Int# -> Word# -> Char# -> Int
unlifted 1# _ _ = 1
unlifted 2# 3## 'c'# = 2
unlifted -1# _ _ = 3
unlifted 1# 3## _ = 4

knownText :: Int
knownText = case "abc" :: String of
  'a' : 'b' : _ -> 1
  _ -> 2

knownNumber :: Int
knownNumber = case (3 :: Int, 'x', 2.5 :: Double) of
  (3, 'x', 2.5) -> 1
  (4, _, _) -> 2
  (3, _, _) -> 3

bound :: Int -> Int
bound n = case n of
  5 -> case n of { 5 -> 1; 6 -> 2 }
  _ | 5 <- n -> 3
    | 6 <- m -> 4
    | 7 <- k -> 5
  where
    m = 6
    k = n + 1
