{-# LANGUAGE DeriveGeneric, GADTs, PolyKinds, StandaloneKindSignatures #-}
-- | Matching and unifying write `Type` as `TYPE LiftedRep`. In constructors and in instances of type families it stays that way.
module KeptKinds where

import Data.Kind (Type)
import GHC.Generics (Generic1)

newtype Plain a = Plain (Maybe a) deriving Generic1
data Boxed a = Boxed (Maybe a) deriving Generic1

-- With a type variable that stays, the substitution makes `Type` of it.
data Tagged b a = Tagged (Maybe a) deriving Generic1

newtype Inside f a = Inside (f (Maybe a)) deriving Generic1

type Rep :: k -> Type
data Rep a where
  TypeRep :: Rep Type
  ArrowRep :: Rep a -> Rep b -> Rep (a -> b)
