module DerivErrGenerics where

import GHC.Generics

data T = forall a. MkT a

deriving instance Generic T
