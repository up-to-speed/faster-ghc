{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module Argument (f, after) where
import Synonyms
import Patterns
f :: [D] -> Int
f ds = size [ x | P { pone = x } <- ds ]
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
