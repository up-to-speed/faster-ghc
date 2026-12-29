{-# LANGUAGE PatternSynonyms #-}
module Equations (f, after) where
import Synonyms
import Patterns
f :: D -> Int
f (P { pone = 1 }) = 2
f (P { pone = x }) = x
f _ = 0
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
