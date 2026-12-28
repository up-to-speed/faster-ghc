-- flags: -fsort-by-subsumption-hole-fits -fno-max-valid-hole-fits -fshow-type-app-vars-of-hole-fits
-- What can be used in fewer places comes first.
module HoleFitsByGenerality where

import Data.List (sort)
import Prelude (Bool, Int, Ord, id, reverse)

numbers :: [Int] -> [Int]
numbers = _

own :: Ord a => [a] -> [a]
own = sort
