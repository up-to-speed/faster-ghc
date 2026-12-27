{-# LANGUAGE Haskell2010 #-}

module OccursCheck where

search :: (b -> Maybe (Bool, b)) -> Bool
search = search

f = search Just
