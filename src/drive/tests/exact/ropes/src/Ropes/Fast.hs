{-# OPTIONS_GHC -fregs-graph #-}
-- | Only GHC has this register allocator, no other compiler. The test adds a function to "Ropes.Table" that has the name of a word here.
module Ropes.Fast (sumTo) where

import Ropes.Table ()

sumTo :: Int -> Int
sumTo n = go 0 n
  where
    go acc 0 = acc
    go acc i = go (acc + i) (i - 1)
