module Repeated where

import Prelude hiding (lookup)

size :: Int
size = 1

size :: Int
size = 2

other :: Int -> Int
other 0 = 1

third :: Int
third = 3

other 1 = 2

data A = One | Two

data B = Two | Three

data A = Four

class C a where
  method :: a

method :: Int
method = 3

type S = Int
type S = Bool

infixl 5 +++
infixr 5 +++

(+++) :: Int -> Int -> Int
a +++ b = a

pair :: Int -> Int -> Int
pair x x = x

nested :: (Int, [Int]) -> Int
nested (y, y : z : z) = y

local :: Int
local = let a = 1; b = 2; a = 3 in a + b

lambda :: Int -> Int -> Int
lambda = \n n -> n

unused :: Int -> Int

infix 4 ???

{-# INLINE missing #-}
{-# NOINLINE size #-}
{-# INLINE size #-}

poly :: forall a a. a -> a
poly = undefined
