{-# LANGUAGE LinearTypes, GADTs #-}
module LinearNewtype where

newtype N where
  N :: Int -> N

newtype O where
  O :: Int %1 -> O

f :: N %1 -> Int
f (N x) = x
