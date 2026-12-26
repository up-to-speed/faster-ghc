{-# LANGUAGE ConstraintKinds, KindSignatures #-}
module NoConstraint where
import Data.Kind (Constraint)
type N = (() :: Constraint)
f :: N => Int -> Int
f x = x
