{-# LANGUAGE PolyKinds, DataKinds, TypeFamilies, StandaloneKindSignatures, UndecidableInstances #-}
module Kinds where

import Data.Kind

data P (a :: k) (b :: k) = P

type family Fam (a :: k) :: k
type instance Fam (x :: j) = x

class K (f :: k -> Type) where
  type T f (a :: k) :: Type
  data D f (a :: k)
  m :: f a -> T f a -> Int

newtype App (f :: k -> Type) (a :: k) = App (f a)

instance K Maybe where
  type T Maybe a = [a]
  data D Maybe a = DM a
  m _ _ = 1

instance K (App (f :: k -> Type)) where
  type T (App f) a = f a
  data D (App f) a = DA (f a)
  m _ _ = 2

type Q :: forall k. k -> Type
data Q a where
  Q :: P (a :: k) a -> Q a

type family Closed (a :: k) (b :: k) :: Bool where
  Closed (a :: j) a = 'True
  Closed (f a) (g b) = Closed a b
  Closed a b = 'False

type Syn (f :: k -> Type) = App f

useP :: P (a :: k) b -> App (f :: k -> Type) a -> Q b -> Int
useP _ _ _ = 3
