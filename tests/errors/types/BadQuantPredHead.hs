{-# LANGUAGE QuantifiedConstraints, TypeFamilies #-}

module BadQuantPredHead where

import Data.Kind

class (forall a. A t a => A t [a]) => B t where
  type A t a :: Constraint
