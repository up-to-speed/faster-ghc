{-# LANGUAGE DataKinds, KindSignatures #-}
-- The error about `Shape` is the only one: `'Round` may be used as any type after it.
module PromotedFromRefusedType where

import Data.Proxy

data Shape = Round (Maybe Maybe) | Flat

a :: Proxy 'Round
a = Proxy

b :: Proxy ('Flat :: Bool)
b = Proxy
