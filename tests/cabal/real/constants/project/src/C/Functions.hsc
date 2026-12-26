{-# LANGUAGE ForeignFunctionInterface #-}
module C.Functions where
import Foreign.C.Types

#def int doubled(int x) { return 2 * x; }
#def struct made { char a; short b; };

foreign import ccall unsafe "doubled" doubled :: CInt -> CInt

madeSize :: Int
madeSize = #size struct made
