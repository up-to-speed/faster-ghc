module HoleRecord where

data R = R { name :: String, size :: Int, next :: Maybe R }

r :: R
r = R { name = "r", size = _size, next = _ }

grow :: R -> R
grow x = x { size = _ (size x) }
