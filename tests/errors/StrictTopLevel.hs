{-# LANGUAGE MagicHash, UnboxedTuples, BangPatterns #-}
module StrictTopLevel where

import GHC.Exts

-- With one of these GHC doesn't look into any binding, so nothing is said about `later`.
!first = length "abc"

number = 3#

!(p, q) = (True, False)

(# a, b #) = (# 1, 2 #)

typed :: Int#
typed = number +# 1#

fine :: Int
fine = 3

later :: Int -> Int
later n = let recursive = m +# 1#; m = recursive in n
