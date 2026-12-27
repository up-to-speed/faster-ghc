{-# LANGUAGE Haskell2010, StandaloneKindSignatures, ExplicitForAll #-}

module IllegalKind where

import Data.Kind

type T :: forall k. Type
data T
