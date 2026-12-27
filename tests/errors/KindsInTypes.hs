module KindsInTypes where

data T = A (Maybe) | B Int

data S f = S (f Int) f

type P = Maybe Maybe

newtype N = N (Either Int)

class C f where
  op :: f a -> f

instance C Int where
  op = undefined
