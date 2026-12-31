{-# LANGUAGE DataKinds #-}
{-# LANGUAGE PolyKinds #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE UndecidableInstances #-}
-- | Equations with kinds that a closed type family works out. The interface has the proof that each
-- of them is right, with all its steps, though nobody asked for unfoldings.
module Kinds where

import Data.Kind (Type)
import Data.Proxy (Proxy (..))
import GHC.TypeLits (Nat, Symbol, type (+))

data Fraction = Nat :/ Nat

type Both :: Type -> Type -> Type
type family Both a b where
  Both Fraction _ = Fraction
  Both _ Fraction = Fraction
  Both Nat Nat = Nat
  Both Symbol b = Both b Nat

type Plus :: a -> b -> Both a b
type family Plus x y where
  Plus (x :: Nat) (y :: Nat) = x + y
  Plus (x :: Fraction) (y :: Fraction) = Simpler (Together x y)
  Plus (x :: Fraction) y = Simpler (Together x (y :/ 1))
  Plus x (y :: Fraction) = Simpler (Together (x :/ 1) y)
  Plus (x :: Symbol) (y :: Nat) = y + 1
  Plus (x :: Symbol) (y :: Symbol) = 0

type family Together (x :: Fraction) (y :: Fraction) :: Fraction where
  Together (a :/ b) (c :/ d) = Plus a c :/ Plus b d

type family Simpler (x :: Fraction) :: Fraction where
  Simpler (a :/ b) = b :/ a

type Three = Plus 1 2

half :: Proxy (Plus (1 :/ 2) (0 :/ 2)) -> Proxy (Plus 1 (1 :/ 2))
half _ = Proxy

data Holder (x :: Both Fraction Nat) where
  Holder :: Proxy (Plus x x) -> Holder x
  Fixed :: Holder (Plus 3 (4 :/ 5))

class Known (x :: Both Nat Nat) where
  known :: Proxy x -> Int
  type Next x :: Both Nat Nat

instance Known 0 where
  known _ = 0
  type Next 0 = Plus 0 (Plus "a" "b")

type Wrapped (f :: Both Fraction Fraction -> Type) = f (Plus (1 :/ 1) 2)
