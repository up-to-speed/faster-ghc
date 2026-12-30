{-# LANGUAGE CPP #-}
module Refused where

#if 'ab' == 24930
#error "no"
#endif
