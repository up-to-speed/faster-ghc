-- flags: -XHaskell98
module ParseSemicolons where

f :: Bool -> IO ()
f x = do
  if x && not x
  then print 1
  else do
    print 2
  if x then print 1
  else print 2
