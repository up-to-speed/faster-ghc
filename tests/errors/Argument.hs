module Argument where

import qualified Data.Map as M
import Data.List (sortBy, foldl')

data Shape = Circle Double | Square { side :: Int, name :: String }

area :: Shape -> Double
area (Circle r) = r * r
area (Square s _) = s * s

twice :: (a -> a) -> a -> a
twice f x = f (f x)

one, two, three :: Int
one = twice (+ 1) "one"
two = area (Circle 2)
three = length 'x'

label :: Shape -> String
label s = case s of
  Circle r -> "circle " ++ r
  Square { name = n } -> n ++ side s

names :: M.Map Int String
names = M.insert "a" 1 M.empty

add :: Int -> Int -> Int
add x y = x + y

partial :: Int
partial = add 1

toomany :: Int
toomany = add 1 2 3

list :: [Int]
list = [1, 2, "three", True]

pair :: (Int, String)
pair = (1, 2, "x")

choose :: Bool -> Int
choose b = if b then 1 else "no"

cond :: Int -> Int
cond n = if n then 1 else 0

io :: IO ()
io = do
  line <- getLine
  let n = length line
  putStrLn n
  print (n + line)
  return n

ordered :: [Int]
ordered = sortBy compare (Just 1)

total :: Int
total = foldl' (+) "" [1, 2, 3]

local :: Int -> Bool
local x = go x
  where go y = y ++ x
