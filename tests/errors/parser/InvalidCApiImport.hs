{-# LANGUAGE CApiFFI #-}

module InvalidCApiImport where

import Foreign.Ptr

foreign import capi "wrapper" mk :: (Int -> Int) -> IO (FunPtr (Int -> Int))
