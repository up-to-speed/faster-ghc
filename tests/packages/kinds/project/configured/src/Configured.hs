{-# LANGUAGE CPP #-}
module Configured (size, fromBuildInfo, word) where

#include "config.h"

size, fromBuildInfo :: Int
size = SIZE
fromBuildInfo = FROM_BUILDINFO

word :: String
word = WORD
