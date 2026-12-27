{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE PolyKinds #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE TypeFamilies #-}
module TelescopesInTypes where

import Data.Kind (Type)
import Data.Proxy (Proxy (..))

data SameKind :: k -> k -> Type

data Hidden = forall a k (b :: k). Hidden (SameKind a b)

data Shown where
  Shown :: forall a k (b :: k). SameKind a b -> Shown

type family Size a
type instance forall a k (b :: k). Size (SameKind a b) = Int

type Early = forall a k (b :: k). SameKind a b -> Type

class Holds (a :: Type) where
  hold :: forall b k (c :: k). a -> SameKind b c

data Fixed = forall k (a :: k). Fixed (Maybe a)
