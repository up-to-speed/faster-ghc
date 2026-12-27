module StdCall where

foreign import stdcall "f" f :: Int -> IO ()
