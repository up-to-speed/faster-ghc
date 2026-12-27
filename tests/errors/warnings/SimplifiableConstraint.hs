{-# LANGUAGE FlexibleContexts #-}

module SimplifiableConstraint where

f :: Eq [a] => a -> a -> Bool
f x y = [x] == [y]
