{-# LANGUAGE Haskell98 #-}
module DerivingHaskell98 where

import Data.Data
import GHC.Generics

data T a = T a deriving (Functor, Generic, Data)

newtype N = N Int deriving (Num)

class Cl a
data U = U deriving Cl
