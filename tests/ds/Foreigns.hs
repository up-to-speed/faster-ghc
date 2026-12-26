{-# LANGUAGE ForeignFunctionInterface, CApiFFI, InterruptibleFFI #-}
-- | Every kind of foreign declaration. Never run, only compiled.
module Foreigns where
import Foreign
import Foreign.C

foreign import ccall "wrapper" mk :: (CInt -> Double -> IO CInt) -> IO (FunPtr (CInt -> Double -> IO CInt))
foreign import ccall "wrapper" mk0 :: IO () -> IO (FunPtr (IO ()))
foreign import ccall "dynamic" call :: FunPtr (CInt -> Double -> IO CInt) -> CInt -> Double -> IO CInt
foreign import ccall "math.h sin" csin :: Double -> Double
foreign import ccall "&free" pfree :: FunPtr (Ptr a -> IO ())
foreign import ccall "&errno" perr :: Ptr CInt
foreign import capi "stdio.h puts" cputs :: Ptr CChar -> IO CInt
foreign import capi "stdio.h value EOF" ceof :: CInt
foreign import capi interruptible "math.h fabs" cfabs :: Double -> IO Double
foreign import ccall unsafe "toupper" up :: CInt -> CInt
foreign import ccall unsafe "isalpha" alpha :: CInt -> Bool
foreign import ccall unsafe "setb" setb :: Bool -> IO ()
foreign import ccall unsafe "sp" sp :: StablePtr a -> IO (StablePtr a)

newtype MyInt = MyInt CInt
foreign import ccall "abs" myAbs :: MyInt -> IO MyInt

foreign export ccall triple :: Int -> Int
foreign export ccall "other_name" noisy :: CInt -> Double -> IO CInt
foreign export ccall nothing :: IO ()

triple :: Int -> Int
triple x = 3 * x
noisy :: CInt -> Double -> IO CInt
noisy x _ = return x
nothing :: IO ()
nothing = return ()
