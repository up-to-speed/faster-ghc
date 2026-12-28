{-# LANGUAGE CPP, ForeignFunctionInterface, GHCForeignImportPrim, MagicHash, UnliftedFFITypes #-}
module Mixed (numbers) where

import Foreign.C.Types (CInt (..))
import GHC.Exts (Int (..), Int#)

foreign import ccall unsafe "mixed.h one" c_one :: CInt
foreign import ccall unsafe "mixed.h two" c_two :: CInt
foreign import ccall unsafe "mixed.h three" c_three :: CInt
foreign import prim "mixed_fourzh" four# :: Int# -> Int#

numbers :: [Int]
numbers = [fromIntegral c_one, fromIntegral c_two, fromIntegral c_three, four 0, FROM_CPP_OPTIONS]

four :: Int -> Int
four (I# x) = I# (four# x)
