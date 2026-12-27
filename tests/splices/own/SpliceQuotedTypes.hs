{-# LANGUAGE TemplateHaskell, TypeFamilies, GADTs, DerivingStrategies, DerivingVia, DataKinds, RoleAnnotations, TypeData #-}
-- Types declared in a quotation, as messages show them
module SpliceQuotedTypes where

import Data.Kind (Type)
import Language.Haskell.TH (Dec, Q)

types :: Q [Dec]
types = [d|
  data Plain
  data Colour = Red | Green | Blue deriving (Eq, Show)
  data Pair a b = Pair a b | a :*: b | Named { first :: a, second, third :: !b }
  newtype Age = Age { years :: Int } deriving stock Show deriving newtype (Num, Eq) deriving Ord via Int
  data Some = forall a. (Show a, Eq a) => Some a | Show Int => Other {-# UNPACK #-} !Int
  data Exp :: Type -> Type where
    Lit, Lit' :: Int -> Exp Int
    If :: forall a. Show a => Exp Bool -> Exp a -> Exp a -> Exp a
    Rec :: { field :: Int } -> Exp Bool
    deriving stock Foldable
  type Name = String
  type a + b = Either a b
  type (a & b) c = (a, b, c)
  type Alias :: Type -> Type
  type Alias a = [a]
  type role Pair nominal _
  type data Universe = Star | Planet
  data {-# CTYPE "stdio.h" "FILE" #-} File
  wrong :: Missing
  wrong = 1
  |]
