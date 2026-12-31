{-# OPTIONS_GHC -O #-}
-- | The rules for 'map' have a lambda in their templates (@mapFB c (\x -> x)@), and so the functions here are matched with it: they turn out to be other
-- functions long before anybody gets to the call stacks in them.
module Counted (counts, pairs) where

import Data.List (group)
import Ends (ends, firsts)

counts :: Eq a => [a] -> [(Int, a)]
counts = map ends . group

pairs :: [[a]] -> Int -> [(a, [a])]
pairs xs n = map firsts (take n xs)
