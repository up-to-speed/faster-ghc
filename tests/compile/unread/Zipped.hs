{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module Zipped (f, after) where
import Synonyms
import Patterns
f :: [D] -> [[Int]]
f ds = [ [ x, y ] | P { pone = x } <- ds | Q { qone = y } <- ds ]
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
