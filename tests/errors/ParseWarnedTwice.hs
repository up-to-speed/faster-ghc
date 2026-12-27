{-# OPTIONS_GHC -Wall #-}
module ParseWarnedTwice where

g :: Int -> Int
g x =
	x	+ 1

h x = !x
	+ (x -> x)
