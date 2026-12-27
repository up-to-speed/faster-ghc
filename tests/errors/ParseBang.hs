-- flags: -XHaskell2010
module ParseBang where

f :: Int -> Int -> Int
f !x y = x + y

g :: [Int] -> Int
g l = go 0 l where
  go !n [] = n
  go !n (_ : r) = go (n + 1) r
