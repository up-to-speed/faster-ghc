module Semigroups where

import Data.Monoid

newtype MaxI = MaxI Int

instance Monoid MaxI where
  mempty = MaxI minBound

instance Semigroup (Pair a) where
  Pair a b <> Pair c d = Pair (a <> c) (b <> d)

data Pair a = Pair a a

a :: Int
a = 1 <> 2

b :: String
b = mconcat ["a", 'b', "c"]

c = foldMap Sum ["a"]

d :: Sum Int
d = Sum 1 <> Product 2

e = getAll (foldMap even [1, 2])
