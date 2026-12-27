{-# LANGUAGE GADTs #-}

module Untouchable where

data T a where
  TInt :: T Int
  TBool :: T Bool

f TInt = 1
f TBool = True

g t x = case t of
  TInt -> x + 1
  TBool -> x
