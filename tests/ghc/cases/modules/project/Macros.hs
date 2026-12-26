{-# LANGUAGE CPP #-}
module Macros where
#if MIN_VERSION_base(4,18,0)
f :: [Int] -> [Int]
f m = map negate m
#endif
