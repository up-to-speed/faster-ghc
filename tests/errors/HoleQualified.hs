module HoleQualified where

import qualified Data.Map as M
import Data.Maybe (fromMaybe)

size :: M.Map Int String -> Int
size m = _ m

look :: M.Map Int String -> String
look = fromMaybe "" . _look
