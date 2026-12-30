{-# LANGUAGE CPP #-}
module Warns where

x :: Int
#if 'ab' == 24930
x = 1
#else
x = 2
#endif
