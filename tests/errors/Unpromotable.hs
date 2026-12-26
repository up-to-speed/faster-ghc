module Unpromotable where

import Data.Proxy

x = True

data Bad = Bad 'x

data AlsoBad = AlsoBad { a :: Int, b :: Either Int 'a }

f :: Proxy 'length -> ()
f _ = ()
