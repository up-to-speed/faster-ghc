module Unbound where

lonely :: Int -> Int

infixl 5 +++

{-# INLINE nothere #-}

x, y :: Int
x = 3

class C a where
  c :: a
  {-# MINIMAL d #-}

instance C Int where
  c = 3
  e = 4

type instance Fam Int = Bool

deriving instance Show Missing
