{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module Local (f, after) where
import Synonyms
import Patterns
f :: [D] -> Int
f ds = go ds where { go [] = 1; go (e : es) = size [ x | P { pone = x } <- [e] ] + go es }
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
