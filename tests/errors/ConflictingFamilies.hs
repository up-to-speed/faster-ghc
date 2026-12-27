{-# LANGUAGE TypeFamilies #-}
module ConflictingFamilies where

type family F a

type instance F Int = Bool
type instance F Int = Char
type instance F [a] = a
type instance F [Int] = Bool

data family D a

data instance D Int = A
data instance D Int = B

class C a where
  type T a

instance C Int where
  type T Int = Bool

type instance T Int = Char
