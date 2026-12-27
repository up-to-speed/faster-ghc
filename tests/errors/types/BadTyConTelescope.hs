module BadTyConTelescope where

import Data.Proxy

type T a k = Proxy (a :: k)
