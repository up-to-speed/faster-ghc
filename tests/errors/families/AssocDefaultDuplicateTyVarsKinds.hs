{-# LANGUAGE TypeFamilies #-}

module AssocDefaultDuplicateTyVarsKinds where

class C a where
  type T a b
  type T b b = Int
