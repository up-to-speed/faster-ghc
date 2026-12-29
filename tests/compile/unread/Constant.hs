{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module Constant (f, after) where
import Synonyms
import Patterns
f :: [Int]
f = [ x | P { pone = x } <- [dd] ]
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
