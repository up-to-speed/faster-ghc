-- flags: -fprint-unicode-syntax -fprint-explicit-foralls -fprint-explicit-kinds
{-# LANGUAGE RankNTypes, DataKinds, PolyKinds, KindSignatures #-}
module PrintingUnicode where

import Data.Kind
import Data.Proxy

apply :: (forall a. a -> a) -> Int -> Int
apply f = f

one = apply (+ 1)

data T (f :: k -> Type) (a :: k) = T (f a)

two :: T Maybe Int -> T [] Int
two t = t

three :: Proxy 'True -> Proxy 'False
three p = p

four :: (Show a, Ord a) => a -> b -> String
four x y = show y
