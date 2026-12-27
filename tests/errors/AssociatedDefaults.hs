{-# LANGUAGE TypeFamilies #-}
module AssociatedDefaults where

class C a where
  type T a b
  type T a Int = a

class D a where
  type U a b
  type U a a = a

class E a where
  type V a
  type V [a] = a
