module BadSourceImport where

import {-# SOURCE #-} Data.List

f :: [Int] -> [Int]
f = sort
