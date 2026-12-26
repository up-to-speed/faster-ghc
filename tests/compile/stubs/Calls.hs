{-# LANGUAGE CApiFFI #-}
-- C code for foreign declarations: wrappers for `capi`, functions behind `wrapper` imports, and exported functions with their header.
module Calls where

import Foreign
import Foreign.C

foreign import capi "math.h sin" csin :: CDouble -> CDouble
foreign import capi "stdio.h value EOF" ceof :: CInt
foreign import capi unsafe "string.h strlen" cstrlen :: CString -> IO CSize
foreign import capi "shapes.h area" area :: Ptr Shape -> IO CDouble

data {-# CTYPE "shapes.h" "struct shape" #-} Shape = Shape

foreign import ccall "wrapper" mkCompare :: (Ptr CInt -> Ptr CInt -> IO CInt) -> IO (FunPtr (Ptr CInt -> Ptr CInt -> IO CInt))
foreign import ccall "wrapper" mkPure :: (Double -> Word8 -> Bool) -> IO (FunPtr (Double -> Word8 -> Bool))
foreign import ccall "dynamic" callCompare :: FunPtr (Ptr CInt -> Ptr CInt -> IO CInt) -> Ptr CInt -> Ptr CInt -> IO CInt

twice :: CInt -> IO CInt
twice n = return (n + n)
foreign export ccall twice :: CInt -> IO CInt

nothing :: IO ()
nothing = return ()
foreign export ccall "do_nothing" nothing :: IO ()

both :: Int64 -> Double -> Double
both a b = fromIntegral a + b
foreign export ccall both :: Int64 -> Double -> Double
