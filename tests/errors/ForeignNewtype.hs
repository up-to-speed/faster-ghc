module ForeignNewtype where

import Data.Monoid (Sum)
import Data.IORef (IORef)
import System.IO.Unsafe
import Foreign.C (CInt)

newtype Own = Own [Int]

foreign import ccall "f1" f1 :: Own -> IO ()
foreign import ccall "f2" f2 :: CInt -> IO (IORef Int)
foreign import ccall "f3" f3 :: (Int -> Int) -> Int
foreign import ccall "f4" f4 :: Sum Int -> IO ()
