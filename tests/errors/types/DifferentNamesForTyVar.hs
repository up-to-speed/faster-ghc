module DifferentNamesForTyVar where

import Data.Kind

type C :: forall k. k -> k -> Type
data C (a :: j) (b :: k) = MkC
