module ParseRec where

f :: IO ()
f = do
  rec x <- return 'a'
  print x
