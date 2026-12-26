{-# LANGUAGE Haskell2010 #-}
module Extensions2 where

import Data.List (sortBy)

tuple :: Int -> (Int, Int, Int)
tuple = (, 1, )

data a :+: b = L a | R b

data List = Nil | Cons { hd :: Int, tl :: List }

pun :: List -> Int
pun Cons { hd } = hd

punMake :: Int -> List
punMake hd = Cons { hd, tl = Nil }

section :: Int -> Int
section x = x + 1 where
  y = ((1 +) 2 `div`) 3

data Proxy a = Proxy

promoted :: Proxy '[Int]
promoted = undefined

number :: Proxy 3
number = undefined

text :: Proxy "a"
text = undefined

con :: Proxy True
con = undefined

instance Show (Proxy Int) where
  show :: Proxy Int -> String
  show _ = ""
