{-# LANGUAGE DataKinds, RoleAnnotations #-}
module Sigs where

import Data.Kind (Type)

type T :: Type -> Type
type T :: Type
data T a = T a

type U :: Type
type role T nominal
type role T phantom
type role V nominal

type role W _
data W a = W a

type X :: a -> a
data X b = X

f :: Int -> _
f = id

g :: _ => Int
g = 1

h :: (Show a, _) => a -> _x
h = undefined

data Y = Y _ | Z (Maybe _)

class Q a where
  q :: a -> _

type S = _

n :: Int -> (forall a. Foo a) -> b
n = undefined

p :: forall (a :: Kind) b. a -> b -> c
p = undefined

neg :: Proxy -1
neg = undefined

j :: Int
j = let r :: a -> forall. b; r = undefined in 1

rec1 :: { a :: Int } -> Int
rec1 = undefined

star :: Proxy (* -> *)
star = undefined
