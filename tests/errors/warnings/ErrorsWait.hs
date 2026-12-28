-- flags: -fdefer-type-errors -Wall
module ErrorsWait where

import qualified Data.List as L

twice :: Int -> Int
twice x = L.nothing x + x Main.g

class C a where { m :: a -> a; m2 :: a }
instance C Int where { m x = not x; m2 = "text" }

data T = forall a. MkT a

open :: T -> Int
open (MkT x) = x

itself x = x x

poly :: (forall a. a -> a) -> Int
poly i = i 3

used :: Int
used = poly (\y -> y + 1)

missing :: String
missing = show id ++ show (read "1") ++ unknown

hole :: Int -> Int
hole n = _ + _rest n
