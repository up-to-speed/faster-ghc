-- flags: -Wall
module Defaults where

import Data.Bits

mean xs = sum xs / fromIntegral (length xs)

power :: Double -> Double
power x = x ^ 2 + x ** 3 + x ^^ 4

mask n = n .&. 255 == 0

text = show 1.5 ++ show 3 ++ show (truncate 2.5)

range = [1, 3 .. 9]

compareAll = [minBound .. maxBound]

shifted = 1 `shiftL` 3
