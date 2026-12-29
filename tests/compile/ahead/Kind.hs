module Kind where

import Sort

class Sort a => Kind a where
    kind :: a -> Int
    kinds :: a -> [Int]
