module ParseInterruptible where

-- Without the extension this is the function's name, and the string is what GHC doesn't expect.
foreign import ccall interruptible "sleep" csleep :: Int -> IO Int
