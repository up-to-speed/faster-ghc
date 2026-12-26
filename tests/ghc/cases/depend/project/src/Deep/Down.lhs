> {-# LANGUAGE PackageImports #-}
> module Deep.Down where
> import safe Data.List as L
> import "containers" Data.Set (Set)
> import Prelude hiding (lookup)
> down :: Int -> Int
> down n = L.length (L.replicate n ())
