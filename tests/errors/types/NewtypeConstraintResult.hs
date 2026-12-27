module NewtypeConstraintResult where

import Data.Kind

newtype N :: Type -> Constraint where
  MkN :: Int -> N a
