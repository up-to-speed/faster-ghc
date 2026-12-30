module ParseLazyApplied where

f x = do
  ~(Just y) z <- x
  pure y
