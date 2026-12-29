module TooManyArguments where

import Data.List (foldl')

greet :: String -> String
greet name = "hello " ++ name

a :: String
a = greet "a" "b"

b :: String
b = greet

c :: Int -> Int
c x y = x + y

d :: Int -> Int -> Int
d x = x

e :: Int
e = foldl' (+) 0

f :: IO ()
f = mapM_ putStrLn "a" "b"

g :: Maybe Int
g = Just 3 4

h :: Int -> String
h n = case n of
  0 -> "zero"
  1 -> 'o'
  2 -> greet

i :: Int
i = let k x = x in k 1 2
