{-# LANGUAGE GHCForeignImportPrim, MagicHash, UnliftedFFITypes #-}

module InvalidCIdentifier where

import GHC.Exts

foreign import prim "not a name" f :: Int# -> Int#
