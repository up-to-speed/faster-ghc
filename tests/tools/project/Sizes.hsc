module Sizes (sizeOfInt, limit) where

#include <limits.h>

sizeOfInt :: Int
sizeOfInt = #{size int}

limit :: Int
limit = #const INT_MAX
