{-# LANGUAGE TypeFamilies #-}

module OverlappingFamily where

import Data.Proxy

type family F a

class C a where
  c :: a -> Int

instance {-# OVERLAPPABLE #-} C a where
  c _ = 1

instance C Int where
  c _ = 2

f :: F Bool -> Int
f x = c x

g :: Proxy a -> F a -> Int
g _ y = c y
