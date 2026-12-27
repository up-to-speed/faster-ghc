{-# LANGUAGE DataKinds, PolyKinds, ScopedTypeVariables, TypeFamilies #-}
module InvisibleKind where

import Data.Kind (Type)

data family Boxed :: forall k. k -> Type
type family Shape :: Type

ofShape :: forall (a :: Shape). Boxed a
ofShape = ofShape

ofType :: forall (a :: Type). Boxed a
ofType = id ofShape
