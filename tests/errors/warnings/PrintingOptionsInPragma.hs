{-# LANGUAGE PolyKinds, KindSignatures #-}
{-# OPTIONS_GHC -Wmissing-signatures -Wmissing-kind-signatures -fprint-explicit-kinds -fprint-explicit-foralls #-}
module PrintingOptionsInPragma where

import Data.Kind
import Data.Proxy

unsigned (_ :: Proxy (a :: Type -> Type)) = ()

same x y = Proxy `asTypeOf` x `asTypeOf` y

data Tagged t a = Tagged a
