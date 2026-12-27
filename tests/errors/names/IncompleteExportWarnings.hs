-- flags: -Wincomplete-export-warnings
module IncompleteExportWarnings ({-# WARNING "slow" #-} f, f) where

f :: Int
f = 1
