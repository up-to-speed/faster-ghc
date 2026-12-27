-- flags: -Wunticked-promoted-constructors
{-# LANGUAGE DataKinds #-}

module UntickedPromotedThing where

import Data.Kind

data Nat = Zero | Succ Nat

data Vec (n :: Nat) (a :: Type) where
  Nil :: Vec Zero a
  Cons :: a -> Vec n a -> Vec (Succ n) a

type L = [Zero, Zero]
type P = Int : '[]
