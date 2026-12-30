{-# OPTIONS_GHC -O2 #-}
-- | A copy of an imported function for one type has a call that a rule covers, but no pass applies the rule. So nothing reads what the rule gives.
module Covered (counted) where

import Ruled

counted :: Int -> [Int]
counted n = map (+ n) (unlikely (n * 2))
