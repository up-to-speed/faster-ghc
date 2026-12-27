module ParseThenOnly where

f :: Int -> IO ()
f x = do
  if x > 1
    print x
    else print 2
