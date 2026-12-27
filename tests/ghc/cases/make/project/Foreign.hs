module Main where

import Foreign.C.Types

foreign import ccall "twice" twice :: CInt -> CInt

main :: IO ()
main = print (twice 21)
