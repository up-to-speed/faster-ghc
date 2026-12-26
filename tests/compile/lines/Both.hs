{-# LINE 1 "Both.hsc" #-}
{-# LANGUAGE CPP #-}
{-# LINE 2 "Both.hsc" #-}
module Both (Both (..), width) where

{-# LINE 4 "Both.hsc" #-}
#include "width.h"
import Made
{-# LINE 6 "./Made.hsc" #-}

data Both = Both { left :: Int, right :: Int } deriving (Eq, Show)

width :: Both -> Int
{-# LINE 9 "Both.hsc" #-}
width b = WIDTH + left b + size
