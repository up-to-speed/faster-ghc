module HoleNamed where

import Data.List (sortBy)

largest :: (Ord a, Show a) => [a] -> Maybe a
largest [] = Nothing
largest xs = Just (_pick (sortBy compare xs))
