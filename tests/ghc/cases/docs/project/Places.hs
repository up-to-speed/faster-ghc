{-# LANGUAGE CPP #-}
-- | In this file
module Places (
#include "listed.h"
  c
  ) where

-- | A number
a :: Int
a = 1

#ifdef __GLASGOW_HASKELL__
-- | Only for GHC, see 'a'
b :: Int
b = 2
#endif

# 100 "elsewhere.hs"
-- | From another file, see 'a'
c :: Int -- ^ its type
c = 3
{-# LINE 7 "Earlier.hs" #-}

-- | From a third one
-- on two lines
d :: Int
d = 4
