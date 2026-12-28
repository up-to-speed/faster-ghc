{-# LANGUAGE ForeignFunctionInterface #-}
module Bundled (bundled) where

import Foreign.C.Types (CInt (..))

foreign import ccall unsafe "bundled" bundled :: CInt
