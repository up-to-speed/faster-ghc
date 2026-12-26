{-# LANGUAGE ExplicitNamespaces, PatternSynonyms #-}
-- | Items of the wrong kind: `type` in front or not, constructors, pattern synonyms.
module ImportKinds where

import Data.Proxy (type Proxy, type AsProxyTypeOf)
import Data.Type.Equality ((~), type (==), (:~:) (Refl), (==))
import GHC.TypeLits (type (+), (+), (*), Nat, type (-))
import Data.Maybe (pattern Just, pattern Maybe)
import Data.Sequence (pattern Empty, Empty, (:<|))
import Data.Monoid (First, getFirst, Last (getFirst))

h :: Int
h = 1
