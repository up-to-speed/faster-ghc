-- flags: -fdefer-out-of-scope-variables
module NamesWait where

import Data.List (sortBy)

f :: [Int] -> [Int]
f xs = sortOn negate xs ++ sort xs

g :: Maybe Int -> Int
g m = Data.Maybe.fromMaybe 0 m

h = Nowhere 1 2
