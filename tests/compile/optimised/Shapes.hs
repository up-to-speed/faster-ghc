{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE FlexibleInstances #-}
-- | Functions to inline, whose constructors the module Callers reads in the order in which GHC looks at alternatives, arguments and the parts of tuples; instances with SPECIALISE;
-- a partial application that is called with more arguments; a function that is strict in a dictionary; and a last binding that is only another name.
module Shapes
  ( Side(..), Near(..), Far(..), Above(..), Below(..), Place(..), place, corners, frame
  , Weighed(..), Crate(..), Pile(..), chain, halt, (<+>)
  ) where

data Side = North Int Int | East Int | South | West Int Int Int

data Near = Near Int Int deriving (Show, Eq)
data Far = Far Int Int deriving (Show, Eq)
data Above = Above Int Int deriving (Show, Eq)
data Below = Below Int Int deriving (Show, Eq)

data Place = IsNear Near | IsFar Far | IsAbove Above | IsBelow Below deriving (Show, Eq)

place :: Side -> Int -> Place
place side n = case side of
  North _ _ -> IsNear (Near n n)
  East _ -> IsFar (Far n n)
  South -> IsAbove (Above n n)
  West _ _ _ -> IsBelow (Below n n)
{-# INLINE place #-}

corners :: Int -> (Near, Far, Below)
corners n = (Near n 1, Far n 2, Below n 3)
{-# INLINE corners #-}

frame :: Int -> Int -> (Above, (Far, Near))
frame a b = let far = Far a b in (Above b a, (far, if a > b then Near a a else Near b b))
{-# INLINE frame #-}

class Weighed a where
  weigh :: a -> Int
  scale :: Int -> a -> a
  heap :: a -> [a] -> [a]
  heap = (:)

newtype Crate = Crate Int deriving Show
data Pile a b = Single a | Mixed a [b] deriving Show

instance Weighed Crate where
  weigh (Crate n) = n
  scale k (Crate n) = Crate (k * n)

instance Weighed a => Weighed [a] where
  {-# SPECIALIZE instance Weighed [Crate] #-}
  weigh = foldr (\x s -> weigh x + s) 0
  scale k = map (scale k)

instance (Weighed a, Weighed b) => Weighed (Pile a b) where
  {-# SPECIALIZE instance Weighed b => Weighed (Pile Crate b) #-}
  weigh (Single a) = weigh a
  weigh (Mixed a bs) = weigh a + weigh bs
  scale k (Single a) = Single (scale k a)
  scale k (Mixed a bs) = Mixed (scale k a) (scale k bs)

-- The function that the fold makes is given one argument more than its definition takes.
chain :: [Int] -> Int -> Int
chain steps = foldr step id steps
  where step k next = if even k then next . (+ k) else \n -> next (n * k)

halt :: Applicative f => Int -> f Int
halt n = pure n *> pure (n + 1)
{-# NOINLINE halt #-}

infixr 6 <+>
(<+>) :: [a] -> [a] -> [a]
(<+>) = mappend
