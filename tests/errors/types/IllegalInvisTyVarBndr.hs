{-# LANGUAGE NoTypeAbstractions #-}

module IllegalInvisTyVarBndr where

import Data.Kind

type T :: forall k. k -> Type
data T @k (a :: k) = MkT
