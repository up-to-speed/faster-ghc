{-# LANGUAGE Haskell2010 #-}

module UnexpectedStandaloneKindSig where

import Data.Kind (Type)

type T :: Type
data T = A
