{-# LANGUAGE MagicHash, UnliftedFFITypes, UnboxedTuples, GHCForeignImportPrim #-}

module NotSimpleUnliftedType where

import GHC.Exts

foreign import prim "f" f :: (# Int#, Int# #) -> Int#
