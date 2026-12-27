{-# LANGUAGE QuantifiedConstraints #-}

module TupleConstraintInst where

f :: (forall a. Eq a => (Show (m a), Ord (m a))) => m Int -> String
f = undefined
