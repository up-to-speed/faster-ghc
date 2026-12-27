{-# LANGUAGE TemplateHaskellQuotes, ForeignFunctionInterface #-}
module QuotedForeignLabel where

import Foreign.Ptr
import Language.Haskell.TH

label :: Q [Dec]
label = [d|
    foreign import ccall "&free" free_address :: FunPtr (Ptr a -> IO ())
  |]
