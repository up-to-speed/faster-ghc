{-# LANGUAGE TypeFamilies #-}

module DisconnectedTyVar where

import Data.Kind

type Fun :: Type -> Type
type Fun a = Type

type C :: forall s. Fun s -> Constraint
class C (f :: Fun t) where
  names :: Proxy' t f

data Proxy' (t :: Type) (f :: Type) = P
