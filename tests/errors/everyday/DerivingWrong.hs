{-# LANGUAGE DerivingStrategies, DerivingVia, DeriveAnyClass, StandaloneDeriving #-}
module DerivingWrong where

import Data.Monoid

data Fun = Fun (Int -> Int) deriving (Show, Eq)

data Opaque = Opaque

data Holder = Holder Opaque Int deriving (Show, Ord)

newtype Total = Total Int deriving (Semigroup, Monoid) via (Sum Bool)

newtype Age = Age Int deriving newtype (Show, Num, Pretty)

class Pretty a where
  pretty :: a -> String

data Tree f = Tree (f (Tree f))
deriving instance Show (Tree f)

data Pair a = Pair a (a -> Int) deriving (Functor, Foldable, Traversable)

data Empty deriving (Enum, Bounded)

data Args = Args Int Bool deriving (Enum, Bounded, Num)

newtype Parser a = Parser (String -> Maybe (a, String)) deriving (Functor, Applicative)
