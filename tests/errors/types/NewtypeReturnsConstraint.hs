module NewtypeReturnsConstraint where

import Data.Kind

type N :: Constraint
newtype N = MkN Int
