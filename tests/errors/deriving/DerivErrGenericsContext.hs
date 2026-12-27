{-# LANGUAGE DatatypeContexts #-}

module DerivErrGenericsContext where

import GHC.Generics

data Eq a => T a = MkT a
  deriving Generic
