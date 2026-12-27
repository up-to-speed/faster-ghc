module DerivingStock where

import Data.Ix

data F = F (Int -> Int) deriving (Show, Eq)

data E deriving Enum

data A = A Int | B deriving (Enum, Bounded)

data P a = P (a -> Int) deriving Functor

data I = I Int | J deriving (Eq, Ord, Ix)

class Pretty a where
  pretty :: a -> String

data T = T deriving Pretty

newtype N = N Int deriving Pretty
