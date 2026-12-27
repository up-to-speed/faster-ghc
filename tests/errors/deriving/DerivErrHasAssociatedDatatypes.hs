{-# LANGUAGE TypeFamilies, DerivingStrategies #-}

module DerivErrHasAssociatedDatatypes where

class C a where
  data D a

instance C Int where
  data D Int = MkD

newtype T = T Int
  deriving newtype C
