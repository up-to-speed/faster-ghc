{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module Mapped (f, after) where
import Synonyms
import Patterns
f :: ([D], [Int]) -> [Int]
f (ds, ns) = map (\ k -> size [ x + k | P { pone = x } <- ds ]) ns
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
