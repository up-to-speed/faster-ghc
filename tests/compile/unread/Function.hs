module Function (f, after) where
import Synonyms
f :: Int -> Int
f x = over (\ z -> case z of { 0 -> takes (\ y -> x); _ -> z })
after :: Int -> Int -> [Int]
after a b = let { q = \ r -> two r (keep a) } in map q [b, keep b]
