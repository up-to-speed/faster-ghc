{-# LANGUAGE TypeFamilies #-}
module AssociatedTypes2 where

class C a where
  type T a

class D a where
  type U a

class E a where
  type W b

instance C Int where
  type T Bool = Char

instance Eq a => D [a] where
  type U [b] = b

type instance T Char = Int
