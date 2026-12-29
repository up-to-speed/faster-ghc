{-# LANGUAGE CPP #-}
module Header (most) where

#include <limits/most.h>

most :: Int
most = MOST
