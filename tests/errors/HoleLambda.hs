module HoleLambda where

f :: [Int] -> [(Int, String)]
f = map (\x -> (x, _ x))

g :: Int -> Int
g n = case n of
  0 -> 1
  m | even m -> _half m
    | otherwise -> let k = m + 1 in _
