{-# LANGUAGE NoFieldSelectors #-}

module FieldSelectorSuppressed where

data P = P { name :: String }

f p = name p
