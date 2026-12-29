{-# LANGUAGE TypeFamilies, PolyKinds, DataKinds, UndecidableInstances #-}
-- | A family whose result kind is a family, too.
module Ratios where

import Data.Kind (Type)
import GHC.TypeNats (Nat)

data Ratio = Nat :% Nat

type family Quotient (a :: Type) (b :: Type) :: Type
type instance Quotient Nat Nat = Ratio

type family (/) (a :: k) (b :: l) :: Quotient k l
type instance (a :: Nat) / (b :: Nat) = a ':% b

newtype Time (unit :: Ratio) = Time Int

class Unit (unit :: Ratio) where name :: Time unit -> String

instance Unit (a ':% b) where name _ = "a ratio"
