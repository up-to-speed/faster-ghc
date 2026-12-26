{-# LANGUAGE MagicHash, UnboxedTuples, PolyKinds, DataKinds, KindSignatures #-}
module RepPoly where

import GHC.Exts

bad :: forall (r :: RuntimeRep) (a :: TYPE r). a -> ()
bad x = ()

apply :: forall (r :: RuntimeRep) (a :: TYPE r) b. (a -> b) -> a -> b
apply f x = f x

lam :: forall (r :: RuntimeRep) (a :: TYPE r). a -> ()
lam = \y -> ()

choose :: forall (r :: RuntimeRep) (a :: TYPE r). (() -> a) -> ()
choose f = case f () of _ -> ()

pair :: forall (r :: RuntimeRep) (a :: TYPE r). (() -> a) -> (# a, Int #)
pair f = (# f (), 1 #)
