module OverflowedLiterals where

import Data.Int
import Data.Word
import Numeric.Natural

a :: Word8
a = 300

b :: Int8
b = -129

c :: Int
c = 9223372036854775808

d :: Word
d = -1

e :: Natural
e = -1

f :: Word8 -> Bool
f 256 = True
f _ = False
