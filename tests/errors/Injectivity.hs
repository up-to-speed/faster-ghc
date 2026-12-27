{-# LANGUAGE TypeFamilyDependencies #-}
module Injectivity where

type family F a = r | r -> a where
  F Int = Bool
  F Char = Bool

type family G a b = r | r -> a b where
  G a Int = [a]
  G a b = Maybe a

type family H a = r | r -> a
type instance H Int = Bool
type instance H Char = Bool
type instance H [a] = a
type instance H (Maybe a) = F a

