-- | A module of which one import fails: the names it would bring aren't complained about.
module ImportPartial where

import Data.List (sortt, nub)
import Data.Maybe (fromJst)

h :: [Int] -> Int
h = fromJst . sortt . nub . undefinedThing
