{-# OPTIONS_GHC -O #-}
-- | Whoever makes the variable `m` in the pattern of `Cells` looks at its type, and so at what stands for the constructor's own variable in it.
module Sized where

import Regions

sizes :: Int -> [Int] -> [Int]
sizes k = map (\n -> n * sizeOf k n + 1)
