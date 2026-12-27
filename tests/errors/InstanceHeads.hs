{-# LANGUAGE Haskell2010, TypeFamilies #-}
module InstanceHeads where

class C a

instance C [Int]
instance C String
instance C a
instance C (a, a)
instance C (Maybe a -> b)

type family F a

instance C (F Int)

type S = Maybe

instance C (S a)
