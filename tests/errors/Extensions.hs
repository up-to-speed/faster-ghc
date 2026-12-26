{-# LANGUAGE Haskell2010 #-}
module Extensions where

import Data.List (sortBy)

tuple :: Int -> (Int, Int)
tuple = (, 1)

apply :: Int
apply = read @Int "1"

infixr 5 `Cons`

data a :+: b = L a | R b

newtype Fix (f :: * -> *) = Fix (f (Fix f))

view :: [Int] -> Int
view (length -> n) = n


data List = Nil | Cons { hd :: Int, tl :: List }

pun :: List -> Int
pun Cons { hd } = hd

sig :: Maybe Int -> Int
sig (Just (x :: Int)) = x

scoped :: (Maybe a) -> (Int, Bool)
scoped = \(y :: Maybe a) -> undefined

tyop :: Either Int :+: Bool
tyop = undefined

promoted :: Proxy 'True
promoted = undefined

number :: Proxy 3
number = undefined

data Proxy a = Proxy

instance Show (Proxy Int) where
  show :: Proxy Int -> String
  show _ = ""


empty :: a -> b
empty x = case x of {}
