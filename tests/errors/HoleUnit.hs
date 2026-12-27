module HoleUnit where

import Control.Monad (when)

go :: Int -> IO ()
go n = do
  when (n > 1) _
  _next
  r <- _ n
  print (r :: Int)
