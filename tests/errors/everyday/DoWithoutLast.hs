module DoWithoutLast where

import Data.IORef

counter :: IO Int
counter = do
  r <- newIORef 0
  modifyIORef r (+ 1)
  let n = readIORef r

sumUp :: [Int] -> IO Int
sumUp xs = do
  r <- newIORef 0
  mapM_ (\x -> modifyIORef r (+ x)) xs
  x <- readIORef r
