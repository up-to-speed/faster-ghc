{-# LANGUAGE Haskell2010 #-}
module NeedsTypeFamilies where

type family F a

class C a where
  type T a

data family D a

instance C Int where
  type T Int = Bool

type instance F Int = Bool
