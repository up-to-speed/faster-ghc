-- flags: -Widentities
module IdentitiesFound where

f :: Int -> Int
f x = fromIntegral x

g :: Integer -> Integer
g x = toInteger x

h :: Double -> Double
h x = realToFrac x
