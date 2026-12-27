{-# LANGUAGE Haskell2010 #-}

module IllegalTupleConstraint where

f :: ((Eq a, Show a), Ord a) => a -> a
f x = x
