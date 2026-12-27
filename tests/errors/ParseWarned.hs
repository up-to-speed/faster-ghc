{-# OPTIONS_GHC -Wall -Wstar-is-type #-}
module ParseWarned where

import Data.Kind

data T (f :: * -> *) = T (f Int)

g :: Int -> Int
g x =
	x +

data U (f :: * -> *) = U (f Int)
