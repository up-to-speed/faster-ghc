{-# LANGUAGE TypeFamilies, UndecidableInstances, DataKinds #-}
module TooDeep where

type family F a where
  F a = F [a]

f :: F Int -> Int
f x = x

class C a
instance C [a] => C a

g :: C a => a -> Int
g _ = 1

h :: Int
h = g 'c'
