{-# OPTIONS_GHC -O #-}
-- | What GHC leaves unread when it optimizes. Reading it takes numbers, which then are missing in the names of local things.
module Unread where

import Unopened

-- No clause uses the field of the newtype, so its coercion stays unread.
pairs :: [Reader a] -> Either Int Bool -> Int
pairs [_, Reader _] (Right True) = 1
pairs (Reader _ : _) (Left _) = 2
pairs (_ : _ : _) (Right False) = 3

-- The object has a name with a number for the function that `map` gets.
scaled :: Int -> Int -> [Int] -> [Int]
scaled n m = map (\x -> x * n + m)
