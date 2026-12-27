{-# LANGUAGE CPP #-}
#include "macros.h"
module Macros where

#if __GLASGOW_HASKELL__ >= 900
new :: Int
new = TWICE(21)
#else
old :: Int
old = 1
#endif

after :: Int
after = new + __LINE__
