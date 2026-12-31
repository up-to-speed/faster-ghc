{-# LANGUAGE AllowAmbiguousTypes, DataKinds, TypeFamilies, UndecidableInstances #-}
-- | Nobody has to know what `Apply Arrow a` is to compile this, though it stands in the type of `choose`.
module Chooses where

import Arrows
import Data.Kind (Type)
import Data.Proxy

data Always b (c :: TyFun a Type)

type instance Apply (Always b) c = b

scaled :: Int -> Int -> [Int] -> [Int]
scaled n m = map (\x -> x * n + m)

chosen :: forall a (d :: Choice Arrow a). Proxy d -> Maybe Int
chosen d = choose @_ @(Always Int) @d d (\_ -> 1) (\_ -> 2)
