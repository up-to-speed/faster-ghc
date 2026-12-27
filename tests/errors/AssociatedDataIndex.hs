{-# LANGUAGE TypeFamilies, PolyKinds, DataKinds, StandaloneKindSignatures #-}
module AssociatedDataIndex where

import Data.Kind (Type)

class Container f where
  data Elem f (a :: k) :: Type
  type Key f (a :: k) :: Type

instance Container (Maybe a) where
  data Elem (Maybe a) (b :: Type) = NoElem
  type Key [a] b = Int

instance Container [a] where
  data Elem (Maybe a) b = ListElem

class C a where
  data D k (a :: k) :: k -> Type

instance C (Maybe a) where
  data D k (a :: k -> Type) :: (k -> Type) -> Type
