{-# LANGUAGE Haskell2010, StandaloneKindSignatures #-}

module UnexpectedKindVar where

import Data.Kind

type D :: k -> Type
data D a = MkD
