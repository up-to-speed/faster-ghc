{-# LANGUAGE NamedWildCards #-}

module IllegalWildcardNamedConstraint where

f :: (Eq a, _w) => a -> a
f x = x
