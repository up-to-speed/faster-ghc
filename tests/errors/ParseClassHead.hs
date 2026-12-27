{-# LANGUAGE Haskell2010, KindSignatures #-}
module ParseClassHead where

import Data.Kind (Type)

class Bla (forall x . x :: Type) where
