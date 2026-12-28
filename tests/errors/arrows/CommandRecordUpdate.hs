{-# LANGUAGE Arrows #-}
module CommandRecordUpdate where

data R = R { field :: Int, other :: Int }

a :: Int -> R
a = proc x -> (id -< x) { field = x -< x, other = 2 }
