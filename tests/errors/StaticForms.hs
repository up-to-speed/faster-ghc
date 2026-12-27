{-# LANGUAGE StaticPointers #-}
module StaticForms where

import GHC.StaticPtr

f :: Int -> StaticPtr Int
f x = static x

g :: Int -> StaticPtr Int
g x = static y
  where
    y = z + 1
    z = x

h :: Int -> StaticPtr (Int -> Int)
h x = static (\v -> v + x + y)
  where y = x
