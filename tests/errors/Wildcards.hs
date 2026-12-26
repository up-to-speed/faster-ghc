module Wildcards where

import Data.List (sort)

plus :: Int -> _ -> Int
plus x y = x + y

sorted :: _ => [a] -> [a]
sorted xs = sort xs

mapped :: (a -> b) -> _
mapped f = fmap f

outer :: a -> [a]
outer x = inner x
  where
    inner :: _ -> _
    inner y = [y, x]
