{-# LANGUAGE PolyKinds, DataKinds #-}

module TelescopeSpecified where

import Data.Kind
import Data.Proxy

data T (a :: Type) (b :: Proxy (c :: a)) (d :: a) = MkT
