-- | Types that the other modules here name without looking at what they stand for: the first look reads this module's interface, which takes numbers. GHC does that
-- when something needs it, often after the pass that brings the program into the form for STG (`src/exact/tostg/prep.blood`).
module Synonyms where
import Far
type S = Far Int Bool
type T = Deep Maybe Int
make :: Int -> S
make n = Far n True
use :: S -> Int
use (Far n _) = n
use _ = 0
yes :: S -> Bool
yes (Far _ b) = b
yes _ = False
takes :: (S -> Int) -> Int
takes f = f (Far 1 True)
takes2 :: (S -> T -> Int) -> Int -> Int
takes2 f n = n
gives :: (Int -> S) -> Int
gives f = use (f 1)
keep :: Int -> Int
keep n = n
{-# NOINLINE keep #-}
two :: Int -> Int -> Int
two a b = a + b
over :: (Int -> Int) -> Int
over f = f 1
