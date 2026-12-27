{-# LANGUAGE TypeFamilies, DerivingStrategies #-}

module DerivErrAssociatedNotLast where

class C a b where
  type T a

instance C Int Int where
  type T Int = Bool

newtype N = N Int
  deriving newtype (C Int)
