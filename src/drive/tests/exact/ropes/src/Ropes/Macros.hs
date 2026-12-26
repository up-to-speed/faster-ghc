{-# LANGUAGE CPP #-}
module Ropes.Macros (ropeLength) where

#include "length.h"
-- From a package:
#include "MachDeps.h"

ropeLength :: Int
#if MIN_VERSION_base(4,0,0) && WORD_SIZE_IN_BITS == 64
ropeLength = LENGTH
#else
ropeLength = 0
#endif
