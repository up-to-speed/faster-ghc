module DerivErrMustHaveExactlyOneConstructor where

import Data.Ix

data T = A Int | B
  deriving (Eq, Ord, Ix, Bounded)
