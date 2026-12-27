{-# LANGUAGE RankNTypes, StandaloneDeriving #-}
module InstanceForallInside where

class C a where
  m :: a -> a

instance (forall a. C [a]) where
  m x = x

data T a = T a

deriving instance (Eq a => Eq (T a))
