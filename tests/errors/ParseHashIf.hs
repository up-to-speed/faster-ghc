module ParseHashIf (sorted) where

import Data.List (sort)
#if MIN_VERSION_base(4,16,0)
import Data.Word (Word8)
#endif

sorted :: [Int]
sorted = sort [3, 1, 2]
