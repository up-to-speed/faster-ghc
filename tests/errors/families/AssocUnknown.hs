{-# LANGUAGE TypeFamilies #-}

module AssocUnknown where

class C a where
  type T a

class D a

instance D Int where
  type T Int = Bool
