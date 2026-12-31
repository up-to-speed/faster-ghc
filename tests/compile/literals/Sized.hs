{-# LANGUAGE Haskell2010, ExtendedLiterals, UnboxedTuples #-}
-- | Without `MagicHash` a name ends before a hash, and `5#` is a number and an operator; `5#Int8` is one literal all the same.
module Sized where

infixl 6 #
( # ) :: Int -> Int -> Int
a # b = a * 10 + b

both :: Int -> Int -> (# Int, Int #)
both q r = (#q, r#)

names :: Int -> Int -> Int
names a b = a#b + 5#b + a#7
{-#INLINE names#-}

small :: Int -> Char
small n = case n of
    0 -> which 5#Int8
    _ -> which' 0x7F#Word16
  where
    which = \x -> case x of { 5#Int8 -> 'a'; -3#Int8 -> 'b'; _ -> 'c' }
    which' = \x -> case x of { 0#Word16 -> 'd'; _ -> 'e' }

minus :: Int -> Int
minus n = n -3#n
