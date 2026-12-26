module Ropes.End (End (..), ends) where

import Ropes.Knot

newtype End = End Knot

instance Eq End where
  a == b = ends a == ends b

ends :: End -> Int
ends (End k) = knots k
