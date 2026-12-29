{-# LANGUAGE DataKinds, PolyKinds #-}
-- `Proxy (Maybe b)` has a first argument that nobody writes: the kind of `Maybe b`. It isn't a `Label`, but GHC speaks of `box` and `Proxy` instead.
module HiddenKindArgument where

import Data.Proxy

data Label

inside :: box Label (Maybe a) -> Proxy a
inside _ = Proxy

known :: Proxy (Maybe b) -> Proxy b
known box = inside box

unknown :: q (Maybe b) -> Int
unknown = result
  where
    result = const (length (show found))
    asked = argument result
    found = inside asked

argument :: (p s -> r) -> Proxy s
argument _ = Proxy

written :: Either Label (Maybe a) -> box Int (Maybe b)
written x = x
