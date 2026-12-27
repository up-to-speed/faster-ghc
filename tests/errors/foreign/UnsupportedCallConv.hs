module UnsupportedCallConv where

foreign import stdcall "f" f :: Int -> IO ()

foreign import javascript "g" g :: IO ()
