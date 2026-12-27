module IOResultExpected where

import Foreign

foreign import ccall "wrapper" f :: (Int -> Int) -> FunPtr (Int -> Int)
