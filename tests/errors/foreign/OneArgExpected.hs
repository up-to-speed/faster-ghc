module OneArgExpected where

import Foreign

foreign import ccall "wrapper" f :: IO (FunPtr ())
