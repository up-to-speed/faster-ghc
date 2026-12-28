{-# LANGUAGE QuantifiedConstraints, TypeFamilies #-}
-- The class is refused, but it keeps its associated type: nothing is said about the instance.
module AssociatedInRefusedClass where

import Data.Kind (Constraint)

class (forall a. Ready t a => Ready t [a]) => Group t where
    type Ready t a :: Constraint

instance Group t => Group [t] where
    type Ready [t] a = Ready t a
