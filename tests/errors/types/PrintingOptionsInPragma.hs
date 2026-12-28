{-# LANGUAGE PolyKinds, KindSignatures #-}
{-# OPTIONS_GHC -Wall -fprint-explicit-kinds -fprint-explicit-foralls #-}
module PrintingOptionsInPragma where

import Data.Kind
import Data.Proxy

unsigned (_ :: Proxy (a :: Type -> Type)) = ()

wrong :: forall (a :: Type -> Type). Proxy a -> Int
wrong x = x
