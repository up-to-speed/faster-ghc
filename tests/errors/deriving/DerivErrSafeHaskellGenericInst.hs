{-# LANGUAGE Safe, Haskell2010, DeriveAnyClass, DerivingStrategies #-}

module DerivErrSafeHaskellGenericInst where

import GHC.Generics

data T = T
  deriving anyclass Generic
