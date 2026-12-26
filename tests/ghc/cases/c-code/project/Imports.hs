module Imports where

import Foreign.C.Types

-- No C code: the compiler calls these itself.
foreign import ccall unsafe "math.h cos" cosine :: Double -> Double
foreign import ccall "stdlib.h abs" absolute :: CInt -> IO CInt
