module DerivErrGenerics1 where

import GHC.Generics

data T a = MkT (a, Int)
  deriving Generic1
