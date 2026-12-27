{-# LANGUAGE Haskell2010 #-}
module NeedsGadts where

data T a where
  A :: Int -> T Int
  B :: T Bool

data E = forall a. Show a => E a

data K a = Show a => K a
