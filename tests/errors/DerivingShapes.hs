{-# LANGUAGE MagicHash #-}
module DerivingShapes where

import Data.Data
import GHC.Exts
import GHC.Generics

data T = T deriving Functor

data U a = U Int deriving (Functor, Foldable, Traversable)

data V a = V (V (a -> Int)) deriving Foldable

data X a where
  X :: X Int
  Y :: X Bool
  deriving (Eq, Generic)

data Unl = Unl Int# deriving (Generic, Show, Read)

data K = K deriving (Maybe, Int, Show Int, Num)
