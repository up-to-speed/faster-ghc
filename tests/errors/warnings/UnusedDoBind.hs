-- flags: -Wall
module UnusedDoBind where

f :: IO ()
f = do
  mapM print [1 :: Int, 2]
  return ()
