{-# LANGUAGE TypeFamilies #-}
module AssociatedTypes where

class C a where
  type T a
  type T a = Int
  type T a = Bool

class D a where
  type U a
  type V a = Int

class E a where
  type W b

instance C Int where
  type T Bool = Char

instance D Int where
  type T Int = Bool
  type U Int = Bool

instance Eq a => D [a] where
  type U [b] = b
