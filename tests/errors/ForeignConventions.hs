module ForeignConventions where

foreign import prim "f11" f11 :: Int -> Int
foreign import stdcall "f12" f12 :: Int -> IO ()
