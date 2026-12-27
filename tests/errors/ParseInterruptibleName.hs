module ParseInterruptibleName where

-- A function of that name
foreign import ccall interruptible :: Double -> Double

wrong :: Int
wrong = interruptible
