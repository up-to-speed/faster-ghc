{-# OPTIONS_GHC -O #-}
module Ends (ends, firsts) where

ends :: [a] -> (Int, a)
ends xs = (length xs, head xs)

firsts :: [a] -> (a, [a])
firsts xs = (head xs, tail xs)
