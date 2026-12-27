module ParseBlock where

import Control.Monad (when)

f :: Bool -> IO ()
f b = when b do
  print 1
  print 2

g :: Maybe Int -> IO ()
g = mapM_ \x -> print x
