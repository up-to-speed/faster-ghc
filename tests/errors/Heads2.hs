{-# LANGUAGE TypeFamilies, DefaultSignatures, DerivingStrategies, DerivingVia #-}
module Heads2 where

import Data.List (sortBy)

data T = T

class C a where
  type F a
  method :: a -> Int
  type F2 a
  data D a

instance C T where
  type F T = Int
  type G T = Int
  type F2 T = Int
  data D T = DT
  method _ = 1
  methood _ = 2
  sortBy = 3

instance Maybe T where

instance forall a. C [a] where

instance (forall a. C (Maybe a)) where

instance C a => forall b. C (Either a b) where

instance Eq T where
  (==) :: T -> T -> Bool
  T == T = True
  other :: Int
  compare _ _ = EQ

instance T where

deriving instance Show T
deriving instance Eqq T
deriving instance Maybe T
deriving via Bar instance Show T
deriving via forall a. Bar instance Show T

data E = E deriving (Show, Maybe, (forall a. Eq))

newtype N = N Int deriving newtype Num deriving stock Foo deriving (Show) via Bar

instance Num T where
  (+), (-) :: T -> T -> T
  {-# INLINE (*) #-}
  {-# INLINE negates #-}

class K a where
  k, l :: a
  k = undefined
  infixl 3 `k`
  default k :: Int => a
  {-# MINIMAL k #-}
