{-# LANGUAGE ForeignFunctionInterface #-}
module Main (main) where

import Foreign.C.String (CString, withCString)
import Foreign.C.Types (CInt (..))
import Mixed (numbers)

foreign import ccall unsafe "length_of" c_length :: CString -> IO CInt

main :: IO ()
main = print numbers >> withCString "from a framework" c_length >>= print
