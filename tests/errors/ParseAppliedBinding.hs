module ParseAppliedBinding where

swap :: (a, b) -> (b, a)
swap both = (second, first)
  where
    pair @(first, second) = both
