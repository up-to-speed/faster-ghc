-- flags: -Wterm-variable-capture
module CapturedTermName where

a :: Int
a = 1

f :: a -> a
f x = x

data T (id :: k) = MkT
