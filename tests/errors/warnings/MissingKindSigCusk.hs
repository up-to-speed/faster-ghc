-- flags: -Wmissing-kind-signatures
{-# LANGUAGE Haskell2010, KindSignatures #-}

module MissingKindSigCusk where

import Data.Kind

data T f a = MkT (f a)

data U (a :: Type) = MkU a
