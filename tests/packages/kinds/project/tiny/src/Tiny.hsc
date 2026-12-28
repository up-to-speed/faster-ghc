{-# LANGUAGE CApiFFI #-}
module Tiny (tiny, constant) where

#include <tiny-c.h>

import Foreign.C.Types (CInt (..))

foreign import capi "tiny-c.h tiny_number" tiny :: CInt

constant :: Int
constant = #{const TINY}
