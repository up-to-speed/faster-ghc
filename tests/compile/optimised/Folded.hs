{-# OPTIONS_GHC -O1 #-}
{-# LANGUAGE MagicHash #-}
-- | Constants that GHC works out with numbers of any size, and shifts and divisions at the edge of what it turns into instructions.
module Folded (farFloats, farDoubles, compared, chosen, shifted, shiftedLess, divided, remainders) where

import Data.Bits
import Data.Int
import Data.Word
import GHC.Exts

farFloats :: (Int, Int)
farFloats = (truncate (3e38 :: Float) `quot` 1000, truncate (1e20 :: Float) `div` 10)

farDoubles :: [Int]
farDoubles =
    [ truncate (1e300 :: Double) + 1, truncate (-1e300 :: Double) * 3, truncate (1e19 :: Double) `rem` 7, negate (truncate (1e40 :: Double))
    , I# (notI# (double2Int# 1.0e60##)), I# (double2Int# 1.0e60## `andI#` 255#), I# (double2Int# 1.0e60## `mulIntMayOflo#` 2#) ]

compared :: [Bool]
compared =
    [ isTrue# (double2Int# 1.0e60## ># 5#), isTrue# (double2Int# 1.0e60## ==# 0#), isTrue# (double2Int# -1.0e60## <# 0#)
    , isTrue# (int2Word# (double2Int# 1.0e60##) `gtWord#` 7##) ]

chosen :: Int -> Int
chosen x = case double2Int# 1.0e60## of { 0# -> x; 1# -> x + 1; _ -> x + 2 }

shifted :: (Word, Word64, Int, Int64)
shifted = (5 `unsafeShiftR` 64, 7 `unsafeShiftR` 64, W# (6## `uncheckedShiftRL#` 64#) `seq` I# (6# `uncheckedIShiftRL#` 64#), -9 `unsafeShiftR` 64)

shiftedLess :: (Word, Word32, Word8, Int, Word64)
shiftedLess = (5 `unsafeShiftL` 64, 5 `unsafeShiftR` 32, 5 `unsafeShiftR` 8, 5 `unsafeShiftL` 64, maxBound `unsafeShiftR` 63)

divided :: Int -> [Int]
divided x = [x `div` 1073741824, x `div` 2147483648, x `div` 1099511627776, x `quot` 1099511627776, x `div` 4611686018427387904]

remainders :: Int -> Word -> ([Int], [Word])
remainders x w = ([x `mod` 1073741824, x `mod` 2147483648, x `rem` 1099511627776], [w `div` 1099511627776, w `mod` 2147483648])
