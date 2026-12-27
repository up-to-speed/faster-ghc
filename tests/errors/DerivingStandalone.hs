{-# LANGUAGE StandaloneDeriving, DerivingStrategies, DerivingVia, DeriveAnyClass, TypeFamilies #-}
module DerivingStandalone where

import Data.Coerce

data G a where
  G1 :: Int -> G Int
  G2 :: a -> G a

deriving instance Eq a => Eq (G a)
deriving instance Bounded (G Int)
deriving stock instance Num (G Int)
deriving newtype instance Show (G Int)

newtype Age = Age Int

deriving via Bool instance Show Age
deriving via (Maybe Int) instance Eq Age

class Assoc a where
  type R a
  r :: a -> R a

instance Assoc Int where
  type R Int = Int
  r = id

deriving newtype instance Assoc Age

deriving instance Show (Maybe Age)
deriving instance Coercible Int Age
deriving instance Eq
