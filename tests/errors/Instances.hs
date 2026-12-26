module Instances where

import Data.List (sort, nub)

data Colour = Red | Green

data Tree a = Leaf | Node (Tree a) a (Tree a)

same :: Colour -> Colour -> Bool
same x y = x == y

text :: Colour -> String
text = show

function :: String
function = show (\x -> x + (1 :: Int))

applied :: String
applied = show map

less :: a -> a -> Bool
less x y = x < y

smallest :: [a] -> a
smallest = head . sort

known :: Eq a => [a] -> a
known xs = head (sort xs)

number :: String
number = "a" + 1

literal :: Bool
literal = 3

insert :: Ord a => a -> Tree a -> Tree a
insert x Leaf = Node Leaf x Leaf
insert x t@(Node l y r)
  | x < y = Node (insert x l) y r
  | otherwise = t

trees :: Tree Colour
trees = insert Red Leaf

printed :: IO ()
printed = print (Leaf :: Tree Int)

nubbed :: [Colour]
nubbed = nub [Red, Green, Red]

divided :: Int -> Int
divided n = n / 2

averaged :: [Int] -> Double
averaged xs = sum xs / fromIntegral (length xs)

monadic :: Tree Int
monadic = do
  x <- Leaf
  return x
