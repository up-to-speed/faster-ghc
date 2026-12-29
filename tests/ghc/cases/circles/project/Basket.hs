module Basket where

import {-# SOURCE #-} Egg

total :: [Egg] -> Int
total eggs = sum (map weight eggs)
