module C.Two (fromCpp, fromCc, version) where

fromCpp, fromCc, version :: Int
fromCpp = #const FROM_CPP
fromCc = #const FROM_CC
version = #const __GLASGOW_HASKELL__
