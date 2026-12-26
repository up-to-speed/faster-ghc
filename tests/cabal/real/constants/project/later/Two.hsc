module C.Two (fromCpp, fromCc, version) where

fromCpp, fromCc, version :: Int
fromCpp = #const NOT_THERE
fromCc = 1
version = 2
