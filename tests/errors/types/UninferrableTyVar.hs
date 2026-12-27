{-# LANGUAGE QuantifiedConstraints #-}

module UninferrableTyVar where

class (forall a. a b ~ a c) => C b c
