{-# LANGUAGE CApiFFI #-}
module Missing where

import Foreign.C.Types

foreign import capi "words.h thrice" thrice :: CInt -> IO CInt
