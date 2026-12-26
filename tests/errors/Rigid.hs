module Rigid where

import Data.Foldable (toList)

convert :: a -> b
convert x = x

first :: (a, b) -> b
first (x, _) = x

number :: a -> Int
number x = x

wrap :: a -> [a]
wrap x = x

selfish x = x x

endless = \xs -> xs : xs

inner :: [a] -> [a]
inner xs = go xs
  where
    go :: [a] -> [a]
    go ys = xs ++ ys

container :: Foldable t => t a -> [b]
container t = toList t

applied :: Monad m => m a -> a
applied action = do
  x <- action
  x

class Shape s where
  area :: s -> Double
  scale :: Double -> s -> s

instance Shape Double where
  area d = d
  scale k s = area
