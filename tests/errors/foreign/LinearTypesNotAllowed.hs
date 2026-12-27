{-# LANGUAGE LinearTypes #-}

module LinearTypesNotAllowed where

foreign import ccall "exp" f :: Double %1 -> Double
