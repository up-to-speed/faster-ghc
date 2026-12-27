-- flags: -XHaskell2010
module ParseSugar where

f :: Int -> Int
f x = if | x > 1 -> 2
         | otherwise -> 3

g :: Maybe Int -> Int
g = \case
  Just x -> x
  Nothing -> 0
