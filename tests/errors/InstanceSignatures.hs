{-# LANGUAGE Haskell2010 #-}
module InstanceSignatures where

data T = T

instance Show T where
  show :: T -> String
  show T = "T"

instance Eq T where
  (==) :: T -> T -> Bool
  T == T = True
