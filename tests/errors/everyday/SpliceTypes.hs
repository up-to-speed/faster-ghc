{-# LANGUAGE TemplateHaskell #-}
module SpliceTypes where

import Language.Haskell.TH

a :: Int
a = $(litE (stringL "x"))

b :: Int
b = $(return 3)

c :: Int
c = $(fail "no such table")

d :: String
d = $(stringE . pprint =<< [| 1 + 2 |]) + 1
