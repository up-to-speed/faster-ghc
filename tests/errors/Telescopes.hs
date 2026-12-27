{-# LANGUAGE DataKinds #-}
{-# LANGUAGE PolyKinds #-}
{-# LANGUAGE RankNTypes #-}
module Telescopes where

import Data.Kind (Type)
import Data.Proxy (Proxy (..))

data SameKind :: k -> k -> Type

-- The kind of `a` is `k`, which comes later.
late :: forall a k (b :: k). SameKind a b -> Int
late _ = 3

inside :: Int -> (forall a j (b :: j). SameKind a b) -> Int
inside n _ = n

list :: forall a b (c :: b). Proxy '[a, c] -> Maybe b
list _ = Nothing

-- Variables of a `forall` in a kind.
wrongKind :: forall k (a :: k). Proxy a -> Proxy (Maybe a)
wrongKind _ = Proxy

twoKinds :: forall i j (a :: i) (b :: j). Proxy a -> Proxy b -> Proxy '[a, b]
twoKinds _ _ = Proxy

deeper :: Int -> (forall k (x :: k). Proxy (Maybe x)) -> Int
deeper n _ = n
