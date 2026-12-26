{-# LANGUAGE CPP #-}
module C.One where

#include "sizes.h"
#include <errno.h>

pairSize, bigAt, pairAlignment :: Int
pairSize = #{size struct pair}
bigAt = #offset struct pair, big
pairAlignment = #{alignment struct pair}

#ifdef __APPLE__
name :: String
name = #{const_str NAME}
#else
name :: String
name = "elsewhere"
#endif

#{enum Int, , E2BIG, EACCES}
