{-# LANGUAGE ConstraintKinds, QuantifiedConstraints, RankNTypes, KindSignatures #-}
module Constraints where

import Data.Kind

type Both a = (Show a, Eq a)

a :: Both a => a -> a -> String
a x y = if x < y then show x else ""

data Dict (c :: Constraint) = c => Dict

b :: Dict (Show a) -> a -> String
b _ x = show x

c :: Dict (Ord (Int -> Int))
c = Dict

newtype Fix f = Fix (f (Fix f))

instance (forall a. Show a => Show (f a)) => Show (Fix f) where
  show (Fix x) = show x

d :: String
d = show (Fix (const 3))

e :: (forall x. Eq (f x)) => f Int -> f Bool -> Bool
e p q = p == q
