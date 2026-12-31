{-# OPTIONS_GHC -O #-}
-- | Functions with a dictionary and a proxy as arguments, whose types ask what kind of type a class method has
module Naturals (following, same) where

import GHC.TypeNats
import Numeric.Natural (Natural)

following :: Natural -> SomeNat
following n = someNatVal (n + 1)

same :: Natural -> Natural -> Bool
same m n = case (someNatVal m, someNatVal n) of
    (SomeNat p, SomeNat q) -> natVal p == natVal q
