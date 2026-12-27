{-# LANGUAGE NoTypeOperators #-}

module TypeEqualityRequiresOperators where

f :: (a ~ b) => a -> b
f = id
