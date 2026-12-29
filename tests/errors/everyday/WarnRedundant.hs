-- flags: -Wredundant-constraints -Wredundant-bang-patterns -Widentities -Wredundant-strictness-flags -Wtype-defaults
{-# LANGUAGE BangPatterns #-}
module WarnRedundant where

f :: (Show a, Eq a, Ord a) => a -> a -> Bool
f a b = a < b

g :: (Monad m, Applicative m) => m Int
g = pure 3

h :: Num a => Int -> Int
h = id

i :: Bool -> Int
i !True = 1
i !False = 2

j :: Int -> Integer
j n = toInteger (fromIntegral n :: Integer)

k = show 3 ++ show (2 ^ 3)

l :: Int -> Int
l n = fromIntegral n
