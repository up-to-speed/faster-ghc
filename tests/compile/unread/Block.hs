{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module Block (f, after) where
import Synonyms
import Patterns
f :: Int -> Int
f d = maybe 1 keep (do { P { pone = x } <- act d; return x })
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
