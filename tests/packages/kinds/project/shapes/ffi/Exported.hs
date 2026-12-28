{-# LANGUAGE ForeignFunctionInterface #-}
module Exported where

import Foreign.C.Types (CInt (..))
import Shapes (area)

foreign export ccall "square_area" squareArea :: CInt -> CInt

squareArea :: CInt -> CInt
squareArea n = fromIntegral (area (fromIntegral n) (fromIntegral n))
