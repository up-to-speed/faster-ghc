{-# LANGUAGE CApiFFI #-}

module ForeignFunctionImportAsValue where

import Foreign.C

foreign import capi "math.h value sqrt" f :: CDouble -> CDouble
