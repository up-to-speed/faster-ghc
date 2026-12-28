{-# LANGUAGE Arrows #-}
module CommandRecordUpdateOfCommands where

data R = R { field :: Int, other :: Int }

a :: Int -> R
a = proc x -> (id -< x) { field = id -< x, other = (id -< x) }
