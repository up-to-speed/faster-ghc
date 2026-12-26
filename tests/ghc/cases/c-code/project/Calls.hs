{-# LANGUAGE CApiFFI #-}
-- | Foreign declarations that need C code
module Calls where

import Foreign.C.String
import Foreign.C.Types
import Foreign.Ptr

foreign import capi "math.h sin" sine :: CDouble -> CDouble
foreign import capi unsafe "words.h twice" twice :: CInt -> IO CInt
foreign import capi "words.h value LIMIT" limit :: CInt
foreign import ccall "wrapper" callback :: (CInt -> Ptr CChar -> IO CInt) -> IO (FunPtr (CInt -> Ptr CChar -> IO CInt))
foreign import ccall "dynamic" call :: FunPtr (CInt -> IO CInt) -> CInt -> IO CInt
foreign export ccall triple :: CInt -> IO CInt
foreign export ccall "say_it" say :: CString -> IO ()

triple :: CInt -> IO CInt
triple n = return (3 * n)

-- | Says it.
say :: CString -> IO ()
say s = peekCString s >>= putStrLn
