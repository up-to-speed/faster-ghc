{-# OPTIONS_GHC -O #-}
{-# OPTIONS_GHC -Wall #-}
-- | A match takes its constructor out of all @COMPLETE@ sets, so here GHC does look at the patterns of an imported module's pragmas for other types.
module Takes (each, Code) where

import Codes (Code)

each :: (a -> Int) -> (a, a, a) -> [Int] -> [Int]
each f (x, y, z) ns = map (\n -> n * f x + f y) (f z : ns)
