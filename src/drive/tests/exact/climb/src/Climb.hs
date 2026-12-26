{-# LANGUAGE PackageImports #-}
-- | Modules of the same name in different packages, and modules that one package offers of another.
module Climb (report) where

import "base" Data.List (sortOn)
import "this" Data.List (longest)
import Data.List.NonEmpty (NonEmpty (..), toList)
import Ropes (total)
import "ropes" Ropes.Again (Knot (..))
import Ropes.Strand

report :: [String]
report = [show total, show Loose, show (longest strands), show (sortOn negate (toList (3 :| [1, 4 :: Int])))]
