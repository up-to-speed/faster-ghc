module Branches where

a :: Int -> String
a n = if n then "yes" else "no"

b :: Int -> String
b n = if n > 3 then n else "no"

c :: Maybe Int -> Int
c m = case m of
  Just x -> x
  Left _ -> 0

d :: Either String Int -> Int
d (Left e) = e
d (Right n) = n

e :: [Int] -> Int
e [] = 0
e (x, xs) = x

f :: Int -> Int
f n | n = 1
    | n > 3 = "x"

g :: (Int, Int) -> Int
g (a, b, c) = a

h :: Maybe Int -> Int
h (Just a b) = a
h Nothing = 0

i :: Bool -> Int
i 'x' = 1
i "x" = 2
i 3 = 3
