{-# LANGUAGE AllowAmbiguousTypes, DataKinds, TypeFamilies, UndecidableInstances #-}
-- | A type whose kind is right only with the equations of a type family: `No` needs a function of the kind `Apply (Apply Arrow a) Void`, and `no` is an `a ~> Void`.
module Arrows where

import Data.Kind (Type)
import Data.Proxy
import Data.Void

data TyFun a b

type a ~> b = TyFun a b -> Type

type family Apply (f :: a ~> b) (x :: a) :: b

data Arrow (a :: TyFun Type (Type ~> Type))

data ArrowFrom a (b :: TyFun Type Type)

type instance Apply Arrow a = ArrowFrom a

type instance Apply (ArrowFrom a) b = a ~> b

data Choice (p :: Type ~> (Type ~> Type)) a = Yes a | No (Apply (Apply p a) Void)

choose :: forall a (p :: Choice Arrow a ~> Type) (d :: Choice Arrow a).
          Proxy d -> (forall (yes :: a). Proxy yes -> Apply p (Yes yes)) -> (forall (no :: a ~> Void). Proxy no -> Apply p (No no)) -> Maybe (Apply p d)
choose _ _ _ = Nothing
