{-# LANGUAGE TypeFamilies #-}

module AssocDefaultDuplicateTyVars where

class C (a :: j) where
  type T (a :: j) (b :: k) (c :: k)
  type T a b b = Int
