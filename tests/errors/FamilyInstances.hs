{-# LANGUAGE TypeFamilies #-}
module FamilyInstances where

type family F a b

type instance F Int = Bool
type instance F Int Bool Char = Bool

type family Closed a where
  Closed Int = Bool

type instance Closed Bool = Int

data family D a

type instance D Int = Bool

data instance F Int Int = X

type S = Int
type instance S = Int
