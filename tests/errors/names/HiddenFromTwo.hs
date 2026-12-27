module HiddenFromTwo where

import Data.Map hiding (alter, map, foldr, filter, null, lookup, take, drop, splitAt)
import Data.Map.Strict hiding (alter, map, foldr, filter, null, lookup, take, drop, splitAt)

x = alter
