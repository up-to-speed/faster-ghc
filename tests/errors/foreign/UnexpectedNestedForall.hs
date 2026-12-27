module UnexpectedNestedForall where

import Foreign

foreign import ccall "malloc" f :: Int -> forall a. IO (Ptr a)
