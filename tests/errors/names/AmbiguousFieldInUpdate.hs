{-# LANGUAGE NoFieldSelectors #-}

module AmbiguousFieldInUpdate where

data T = MkT { not :: Int }

f :: T -> T
f x = x { not = 2 }
