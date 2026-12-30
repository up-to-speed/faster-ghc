{-# LANGUAGE GHC2021, PatternSynonyms, ViewPatterns, UnboxedTuples #-}
-- | View patterns whose function begins with a bracket. Behind one, a comma or another bracket doesn't end the pattern.
module Sections where

pattern Pieces :: a -> [b] -> Maybe a
pattern Pieces names pieces <- Just ((,[]) -> (names, pieces))

first :: Int -> (Int, Bool)
first ((,True) -> x) = x

second :: Int -> (Bool, Int)
second ((True,) -> x) = x

third :: Int -> (Bool, Int, Char)
third ((True,,'c') -> x) = x

fourth :: Int -> Int -> (Int, Bool, Int)
fourth a ((a,,) True -> f) = f

fifth :: [Int] -> [(Int, Char)]
fifth xs = do
  (map (,'a') -> ys) <- [xs]
  ys

sixth :: Int -> Int -> (Int, Int)
sixth a ((,) a -> (b, c)) = (c, b)

seventh :: Int -> (Int, (Int, Int))
seventh a@((,) 1 -> p@((,) _ _)) = (a, p)

eighth :: Int -> Int
eighth ((# , 'x' #) -> (# n, _ #)) = n

ninth :: [Int] -> Int -> [Int]
ninth xs (([] ++) . (: xs) -> ys) = ys

tenth :: ((,) Int Int, ()) -> Int
tenth ((,) a b, ()) = a + b
