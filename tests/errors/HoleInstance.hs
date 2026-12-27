module HoleInstance where

data T a = L | N (T a) a (T a)

instance Functor T where
  fmap f L = L
  fmap f (N l x r) = N (_ l) (f x) _right

instance Show a => Show (T a) where
  show t = _
