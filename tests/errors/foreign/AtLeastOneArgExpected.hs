module AtLeastOneArgExpected where

import Foreign

foreign import ccall "dynamic" f :: Int
