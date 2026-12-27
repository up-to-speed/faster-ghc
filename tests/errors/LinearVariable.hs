{-# LANGUAGE LinearTypes, GADTs #-}
module LinearVariable where

data Pair a b where Pair :: a %1 -> b %1 -> Pair a b

twice :: a %1 -> (a, a)
twice x = (x, x)

never :: a %1 -> ()
never x = ()

inside :: Pair a (Maybe b) %1 -> Maybe a
inside (Pair x (Just y)) = Just x
inside (Pair x Nothing) = Just x

branch :: Bool -> a %1 -> a %1 -> a
branch b x y = if b then x else y

local :: a %1 -> a
local x = let y = x in y

wild :: a %1 -> Int
wild _ = 0

lazy :: (a, b) %1 -> (a, b)
lazy ~(x, y) = (x, y)

lam :: (Int -> Int) -> Int
lam f = f 1

use :: Int
use = lam ((\x -> x) :: Int %1 -> Int)
