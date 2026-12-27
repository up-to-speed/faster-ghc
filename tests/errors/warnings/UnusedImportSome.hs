-- flags: -Wall
module UnusedImportSome (f) where

import Data.List (nub, sort, sortOn)
import Data.Maybe (Maybe (Just, Nothing), fromMaybe)

f :: [Int] -> [Int]
f = sort
