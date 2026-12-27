module FunPtrImportWithoutAmpersand where

import Foreign

foreign import ccall "f" f :: FunPtr (Int -> IO ())
