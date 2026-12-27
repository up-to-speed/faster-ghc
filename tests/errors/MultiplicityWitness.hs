{-# LANGUAGE LinearTypes, GADTs, DataKinds, TypeFamilies #-}
module MultiplicityWitness where

import GHC.Exts (Multiplicity (..))

data Switch (b :: Bool) where
  On :: Switch True
  Off :: Switch False

type family If (b :: Bool) (t :: k) (f :: k) :: k where
  If True t _ = t
  If False _ f = f

depends :: Switch b -> Int %(If b One Many) -> Int
depends On x = x
depends Off _ = 0
