{-# LANGUAGE TypeAbstractions #-}

module BindMultipleVariables where

data T a where
  MkT :: a -> T a

f :: T (Int, Int) -> Int
f (MkT @(a, a) (x, y)) = x + y
