{-# LANGUAGE GHCForeignImportPrim #-}

module ExportPrim where

foreign export prim f :: Int -> Int

f :: Int -> Int
f x = x
