{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
module PatternSynonymsWrong where

import qualified Data.Map as Map

pattern Pair :: a -> b -> (a, b)
pattern Pair x y = (x, y)

pattern Head :: a -> [a]
pattern Head x <- x : _

pattern Even :: Int
pattern Even <- ((`mod` 2) -> 0)

one :: [Int]
one = Head 1

two :: Int
two = case (1, 2) of Pair x -> x

three :: Bool -> Int
three Even = 1
three _ = 2

look :: Map.Map String Int -> Int
look (Map.lookup 'a' -> Just n) = n
look _ = 0
