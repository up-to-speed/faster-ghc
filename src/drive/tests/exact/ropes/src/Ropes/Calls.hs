{-# LANGUAGE CApiFFI #-}
-- | Foreign declarations that need C code, which a C compiler makes a part of the module's object file, and an annotation, whose value is made meanwhile.
module Ropes.Calls (pulled, strength) where

import Foreign.C.Types
import Foreign.Ptr
import System.IO.Unsafe (unsafePerformIO)

foreign import capi "math.h fabs" c_fabs :: CDouble -> CDouble
foreign import ccall "wrapper" mkPull :: (CInt -> IO CInt) -> IO (FunPtr (CInt -> IO CInt))
foreign import ccall "dynamic" callPull :: FunPtr (CInt -> IO CInt) -> CInt -> IO CInt
foreign export ccall "ropes_pull" pull :: CInt -> IO CInt

{-# ANN strength "in newtons" #-}
strength :: Double -> Double
strength x = realToFrac (c_fabs (realToFrac x))

pull :: CInt -> IO CInt
pull n = do
  f <- mkPull (pure . (* 2))
  r <- callPull f n
  freeHaskellFunPtr f
  pure r

pulled :: Int -> Int
pulled n = fromIntegral (unsafePerformIO (pull (fromIntegral n)))
