{-# LANGUAGE TypeFamilies #-}

module AssocInstanceMissing where

class Container f where
  type Elem f
  empty :: f

instance Container [a] where
  empty = []
