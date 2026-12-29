{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module Nested (f, after) where
import Synonyms
import Patterns
f :: [D] -> Int
f ds = size [ size [ x | P { pone = x } <- [d] ] | d <- ds ]
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
