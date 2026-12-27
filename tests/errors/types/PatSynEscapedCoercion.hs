{-# LANGUAGE PatternSynonyms, ViewPatterns, GADTs, DataKinds, TypeFamilies #-}

module PatSynEscapedCoercion where

import Data.Kind
import Data.Type.Equality

data Rep (a :: k) = Rep

type Box :: k -> Type
type family Box where
  Box = Maybe

same :: Rep (a :: k) -> (Type :~: k, Box a)
same = undefined

pattern P :: forall k (a :: k). () => Type ~ k => Box a -> Rep (a :: k)
pattern P x <- (same -> (Refl, x))

pattern Q x <- P (id -> x)
