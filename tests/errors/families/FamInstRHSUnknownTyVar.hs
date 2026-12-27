{-# LANGUAGE TypeFamilies #-}

module FamInstRHSUnknownTyVar where

class C a where
  data D a

instance C Int where
  data D Int = MkD b

type family F a
type instance F Int = c
