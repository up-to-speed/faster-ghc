{-# LANGUAGE ParallelListComp #-}
module BranchSuggestion where

pairs :: [(Int, Char)]
pairs = [ (first, second) | first <- [0 ..] | second <- "abcd", even firs ]

both :: [(Int, Char)]
both = [ (first, second) | first <- [0 ..], even firs | second <- "abcd", secon == 'a' ]
