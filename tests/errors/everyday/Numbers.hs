module Numbers where

average :: [Int] -> Double
average xs = sum xs / length xs

half :: Int -> Int
half n = n / 2

root :: Int -> Int
root n = floor (sqrt n)

percent :: Int -> Int -> Double
percent a b = 100 * a / b

power :: Double -> Double -> Double
power a b = a ^ b

rounded :: Double -> Int
rounded x = x

big :: Integer -> Int
big n = n + 1

mixed :: Int -> Integer -> Integer
mixed a b = a * b

negative :: Int
negative = abs -3

scaled :: Num a => a -> a
scaled x = x * 1.5

middle :: [a] -> a
middle xs = xs !! (length xs / 2)

digits :: Int -> [Int]
digits n = map read (show n)

parity :: Fractional a => a -> Bool
parity x = x `mod` 2 == 0
