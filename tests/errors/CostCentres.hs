module CostCentres where

-- The messages show a cost centre as the source spells it.
quoted :: Int -> Int
quoted n = {-# SCC "quoted.sum" #-} sum [1 .. n] + "1"

plain :: Int -> Bool
plain n = {-# SCC plain #-} n + 1

nested :: Int -> Int
nested n = length ({-# SCC "\100eep" #-} {-# SCC inner #-} not (n > 1))
