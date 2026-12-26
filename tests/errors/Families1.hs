{-# LANGUAGE TypeFamilyDependencies, DataKinds, UndecidableInstances #-}
module Families1 where

type family A a = r | r -> b
type family B a = (r :: k) | r -> a c
type family C a = r | a -> r
type family D a = a | a -> a
type family E a where
  E Int = b
  E [x] = x
  F Int = Bool
  E (Maybe _) = _
  E y = z

type instance G Int = Int

type family H a
type instance H [a] = b
type instance forall a. H (Maybe a) = Int
type instance forall a b. H (Maybe a) = Int
type instance forall a. H (Either a c) = Int

data family DF a
data instance DF Int = DInt | DInt2 b
newtype instance DF [b] = DL b
