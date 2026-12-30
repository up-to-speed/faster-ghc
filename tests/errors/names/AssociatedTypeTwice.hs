{-# LANGUAGE TypeFamilies #-}
module AssociatedTypeTwice (F, G, module AssociatedTypeTwice) where

class C a where
  type F a
  data G a
