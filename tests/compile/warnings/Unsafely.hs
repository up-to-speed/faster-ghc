{-# LANGUAGE GeneralizedNewtypeDeriving, Haskell2010 #-}
{-# OPTIONS_GHC -Wunsafe -Wsafe -Wmissing-export-lists -Wimplicit-prelude -Wmissing-safe-haskell-mode #-}
-- Not safe: it imports an unsafe module.
module Unsafely where

import System.IO.Unsafe
import Data.Coerce as C (coerce)

value :: Int
value = unsafePerformIO (return (C.coerce (1 :: Int)))
