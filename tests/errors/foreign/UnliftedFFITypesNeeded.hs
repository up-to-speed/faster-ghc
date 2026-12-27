{-# LANGUAGE MagicHash #-}

module UnliftedFFITypesNeeded where

import GHC.Exts

foreign import ccall "f" f :: Int# -> Int#
