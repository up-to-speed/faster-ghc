{-# LANGUAGE DataKinds, PolyKinds #-}

module ConstraintInKind where

import Data.Kind

data T :: Show a => a -> Type where
