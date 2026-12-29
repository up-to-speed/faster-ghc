{-# LANGUAGE PatternSynonyms, ParallelListComp #-}
module AfterLet (f, after) where
import Synonyms
import Patterns
f :: Int -> Maybe Int
f d = do { let { e = keep d }; Q { qone = x } <- act e; return (x + e) }
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
