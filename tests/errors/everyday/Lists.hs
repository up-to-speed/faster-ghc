module Lists where

import Data.List

sortOnSnd :: [(a, Int)] -> [(a, Int)]
sortOnSnd = sortBy (\a b -> snd a `compare` b)

unique :: [a] -> [a]
unique = nub

pairs :: [a] -> [b] -> [(a, b)]
pairs xs ys = zip xs

lastTwo :: [a] -> (a, a)
lastTwo xs = (last xs, last (init xs), xs)

flat :: [[a]] -> [a]
flat xs = concatMap xs

appended :: [Int] -> Int -> [Int]
appended xs x = xs ++ x

consed :: [Int] -> Int -> [Int]
consed xs x = xs : x

counted :: String -> [(Char, Int)]
counted s = map (\g -> (head g, length)) (group (sort s))

total :: [Int] -> Int
total = foldr (\acc -> acc + 1) 0

found :: (a -> Bool) -> [a] -> a
found p xs = find p xs

indexed :: [a] -> [(Int, a)]
indexed xs = zip [0 ..] (Just xs)

headOr :: a -> [a] -> a
headOr d = \case { [] -> d; (x : _) -> x }
