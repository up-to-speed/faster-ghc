{-# LANGUAGE HexFloatLiterals #-}
{-# LANGUAGE NegativeLiterals #-}
{-# LANGUAGE NumDecimals #-}
-- | With @NumDecimals@ a literal is an integer if its value is one, however it is written. An
-- exponent of more than 100 leaves it a fraction.
module Decimals where

wholes :: Num a => [a]
wholes = [0.0, 1.0, 10.0, 0010.500e1, 1.5e1, 2.50e1, 100e-2, 0e5, 0.0e-3, 12e0, 1e100, -0.0, -4.0, -1e2, 0x1.8p1, 0x0.0p0, 0x10p-4]

fractions :: Fractional a => [a]
fractions = [0.5, 1.25, 1e-1, 105e-2, 1e101, 0e101, -0.5, -0.0e-101, 0x0.8p0, 0x1p-101]

isZero :: (Eq a, Num a) => a -> Bool
isZero 0.0 = True
isZero 1.0e2 = False
isZero -0.0 = True
isZero _ = False

atInt :: Int
atInt = 3.0e3

atDouble :: (Double, Float)
atDouble = (0.0, 2.50e1)
