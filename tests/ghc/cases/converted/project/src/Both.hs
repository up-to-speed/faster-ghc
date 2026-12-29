{-# LANGUAGE CPP #-}
{-# OPTIONS_GHC -F -pgmF ./turn #-}
module Both (both, place, which) where
#include "more.inc"
#if MIN_VERSION_base(4,10,0)
import Data.List (sortOn)
#else
import Nowhere (sortOn)
#endif
both :: Int
both = @answer
place :: String
place = __FILE__
which :: [Int]
which = sortOn negate [1, __LINE__, MORE]
