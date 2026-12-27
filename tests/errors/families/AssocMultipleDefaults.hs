{-# LANGUAGE TypeFamilies #-}

module AssocMultipleDefaults where

class C a where
  type T a
  type T a = Int
  type T a = Bool
