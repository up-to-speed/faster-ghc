{-# LANGUAGE GHCForeignImportPrim, MagicHash, UnliftedFFITypes #-}

module ForeignImportPrimSafeAnn where

import GHC.Exts

foreign import prim unsafe "stg_f" f :: Int# -> Int#
