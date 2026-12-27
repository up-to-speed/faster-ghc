{-# LANGUAGE DataKinds, KindSignatures, PolyKinds, RankNTypes #-}
module RepresentationOrder where

import GHC.Exts (TYPE)

second :: forall r1 (b :: TYPE r1) r2 (a :: TYPE r2). a -> b -> a -> ()
second x y z = ()
