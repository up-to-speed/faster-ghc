{-# OPTIONS_GHC -Wall -Werror=star-is-type #-}
module ParseWarnedFatal where

data T (f :: * -> *) = T (f Int)

g :: Int -> Int
g x = 
	(x

h = 3
