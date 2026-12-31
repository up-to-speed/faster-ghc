{-# OPTIONS_GHC -O #-}
{-# LANGUAGE DataKinds, KindSignatures, PolyKinds, RoleAnnotations, ScopedTypeVariables, TypeApplications #-}
-- | Coercions between types that differ in an argument nothing depends on, and numbers as types.
module Phantom (Tagged (..), retag, retagAll, sizes, known) where

import Data.Coerce (coerce)
import Data.Proxy (Proxy (..))
import GHC.TypeNats (KnownNat, SomeNat (..), natVal, someNatVal)
import Numeric.Natural (Natural)

newtype Tagged (t :: k) a = Tagged { untag :: a }

retag :: Tagged s a -> Tagged t a
retag = coerce

retagAll :: [Maybe (Tagged 'True a)] -> [Maybe (Tagged "a" a)]
retagAll = coerce

sizes :: Natural -> Natural -> Bool
sizes m n = case (someNatVal (m + 1), someNatVal n) of (SomeNat p, SomeNat q) -> natVal p == natVal q

known :: forall n. KnownNat n => Tagged n Int -> Natural
known t = natVal (Proxy @n) + fromIntegral (untag t)
