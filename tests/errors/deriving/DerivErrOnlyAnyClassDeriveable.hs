module DerivErrOnlyAnyClassDeriveable where

import Data.Kind
import Data.Proxy

class D (c :: Type -> Constraint) where
  name :: Proxy c -> String

class Pretty a

deriving instance D Pretty
