module InstanceOfNothing where

data T a = T a

instance Show T where
  show _ = "T"

instance Functor (T a) where
  fmap f (T a) = T (f a)

instance Eq (T a) where
  T a == T b = a == b

instance Int Bool

instance Num (Maybe a b) where
