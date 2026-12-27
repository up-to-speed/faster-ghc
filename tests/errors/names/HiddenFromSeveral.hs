module HiddenFromSeveral where

import Data.List hiding (sortOn, foldl')
import qualified Data.Map as M
import Data.Foldable hiding (foldl')

x = sortOn id [2, 1]

y = foldl' (+) 0 [2, 1]
