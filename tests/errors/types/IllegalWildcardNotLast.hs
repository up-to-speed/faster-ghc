module IllegalWildcardNotLast where

f :: (_, Eq a) => a -> a
f x = x
