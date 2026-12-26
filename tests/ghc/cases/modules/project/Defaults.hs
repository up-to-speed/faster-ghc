{-# LANGUAGE ConstraintKinds, KindSignatures, DefaultSignatures, RankNTypes #-}
module Defaults where
import Data.Kind (Constraint)
type Nothing_ = (() :: Constraint)
f :: Nothing_ => Int -> Int
f x = x
class C m where
  g :: m -> Int
  g _ = f 1
class D m where
  h :: Functor m => m Int -> m Int
  h = fmap f
