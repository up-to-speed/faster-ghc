{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module Statements (f, after) where
import Synonyms
import Patterns
f :: Int -> IO ()
f n = do { print n; P { pone = x } <- return dd; print (x + n); P { pone = y } <- return dd; print y }
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
