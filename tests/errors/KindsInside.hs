{-# LANGUAGE DataKinds, PolyKinds, GADTs, TypeFamilies #-}
module KindsInside where

import Data.Kind (Type)
import Data.Proxy
import Data.Type.Equality

data Nat = Zero | Succ Nat

same :: Proxy 'Zero -> Proxy 'True
same p = p

wrapped :: Proxy Maybe
wrapped = Proxy :: Proxy Int

equal :: a :~: b -> b :~: c -> a :~: c
equal Refl p = Refl

type family Size (a :: Type) :: Nat where
  Size Int = 'Succ 'Zero

size :: Proxy (Size Bool) -> Proxy 'Zero
size p = p

data Some (f :: k -> Type) where
  Some :: f a -> Some f

unpack :: Some f -> f a
unpack (Some x) = x
