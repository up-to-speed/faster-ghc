module DerivErrGenerics1Existential where

import GHC.Generics

data T a = forall b. MkT b a

deriving instance Generic1 T
