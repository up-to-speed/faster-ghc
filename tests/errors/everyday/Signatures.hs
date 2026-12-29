module Signatures where

a :: a -> b
a x = x

b :: [a] -> a
b xs = sum xs

c :: (Monad m) => m a -> IO a
c m = m

d :: Show a => a
d = "x"

e :: Eq a => a -> b -> Bool
e x y = x == y

f :: (a -> b) -> [a] -> [b]
f g xs = map xs g

g :: Maybe a -> a
g (Just x) = Just x
g Nothing = undefined

h :: Ord a => [a] -> [a]
h [] = []
h (p : xs) = h [x | x <- xs, x < p] ++ p ++ h [x | x <- xs, x >= p]

i :: (Int, a) -> (a, Int)
i p = (fst p, snd p)
