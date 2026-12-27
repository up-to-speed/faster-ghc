module ParseWhenElse where

f :: Int -> IO ()
f x = do
  if x > 1 then print x
  print 2
