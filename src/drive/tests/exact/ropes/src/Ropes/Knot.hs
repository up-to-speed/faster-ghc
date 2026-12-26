-- | This module and "Ropes.End" import each other.
module Ropes.Knot (Knot (..), knots) where

import {-# SOURCE #-} Ropes.End

data Knot = Knot End | Loose

instance Show Knot where
  show k = "knots: " ++ show (knots k)

knots :: Knot -> Int
knots Loose = 0
knots (Knot e) = 1 + ends e
