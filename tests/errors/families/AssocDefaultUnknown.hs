{-# LANGUAGE TypeFamilies #-}

module AssocDefaultUnknown where

type family T a

class C a where
  type instance T a = Int
