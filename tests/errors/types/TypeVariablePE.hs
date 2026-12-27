module TypeVariablePE where

import Data.Proxy

f :: forall a. a -> ()
f _ = ()
  where
    g :: (Proxy a :: forall a. a)
    g = Proxy
