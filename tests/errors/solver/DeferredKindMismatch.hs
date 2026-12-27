-- flags: -fdefer-type-errors
module DeferredKindMismatch where

import Data.Kind
import Data.Proxy

f :: forall (a :: Type). Proxy a -> ()
f _ = ()

g :: ()
g = f (Proxy :: Proxy Maybe)
