module IllegalHsBootForeign where

f :: Int

foreign import ccall "g" g :: Int -> Int
