module Deep.Exports (count) where

import Foreign.C.Types

foreign export ccall count :: CInt -> CInt

count :: CInt -> CInt
count = succ
