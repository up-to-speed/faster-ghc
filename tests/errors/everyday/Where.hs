module Where where

collatz :: Int -> [Int]
collatz 1 = [1]
collatz n = n : collatz next
  where
    next | even n = n `div` 2
         | otherwise = "odd"

search :: Ord a => a -> [a] -> Maybe Int
search x xs = go 0 (length xs)
  where
    go lo hi
      | lo > hi = Nothing
      | x == y = mid
      | x < y = go lo (mid - 1)
      | otherwise = go (mid + 1)
      where
        mid = (lo + hi) `div` 2
        y = xs !! mid

format :: Int -> String
format n = pad ++ digits
  where
    digits = show n
    pad = replicate (5 - digits) ' '

apply :: (a -> b) -> [a] -> [b]
apply f = go
  where
    go [] = []
    go (x : xs) = x : go xs
