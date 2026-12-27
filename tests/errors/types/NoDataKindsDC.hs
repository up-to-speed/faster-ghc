module NoDataKindsDC where

import Data.Proxy

data Nat = Zero

f :: Proxy 'Zero
f = Proxy
