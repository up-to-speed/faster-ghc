{-# LANGUAGE TypeFamilies #-}

module AssocDefaultNonTyVarArg where

class C a where
  type T a b
  type T a [b] = Int
