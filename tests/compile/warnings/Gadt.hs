{-# LANGUAGE GADTs, Haskell2010 #-}
{-# LANGUAGE KindSignatures #-}
-- A type with equalities that a module without GADTs matches on.
module Gadt where

import Data.Kind (Type)

data Value :: Type -> Type where
  Number :: Int -> Value Int
  Truth :: { truth :: Bool } -> Value Bool
  Both :: { left, right :: Value a } -> Value (a, a)
