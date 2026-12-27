module DifferentExportWarnings
  ( {-# DEPRECATED "use g" #-} f
  , {-# WARNING "slow" #-} f
  ) where

f :: Int
f = 1
