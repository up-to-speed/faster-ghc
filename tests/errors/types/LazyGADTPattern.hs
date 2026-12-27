{-# LANGUAGE GADTs #-}

module LazyGADTPattern where

data T where
  MkT :: Show a => a -> T

f :: T -> String
f ~(MkT x) = show x
