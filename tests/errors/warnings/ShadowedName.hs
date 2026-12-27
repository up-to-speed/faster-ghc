-- flags: -Wall
module ShadowedName where

f :: Int -> Int
f x = let x = 2 in x

g :: Int -> Int
g map = map
