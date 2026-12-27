{-# LANGUAGE Safe #-}

module SafeHaskellMustBeInIO where

foreign import ccall "sin" c_sin :: Double -> Double
