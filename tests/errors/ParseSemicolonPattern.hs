module ParseSemicolonPattern where

f e = do
  (a; b) <- e
  a
