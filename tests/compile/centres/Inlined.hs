{-# LANGUAGE BangPatterns #-}
-- | Functions with a cost centre that are used once: GHC puts their code where they are used, and the cost centre stays around what a `case` looks at.
module Inlined (check, sums, pick, both, strictly) where

data E = Plus E E | Num Int | Neg E

{-# SCC unify #-}
unify :: (Int -> Int) -> Maybe Int -> Int -> Int -> Maybe Int
unify !f !e !a !b = case step f e a b of
  Left _ -> Nothing
  Right s -> Just s

step :: (Int -> Int) -> Maybe Int -> Int -> Int -> Either String Int
step f (Just n) a b | a == b = Right (f n)
step _ _ _ _ = Left "different"

check :: (Int -> Int) -> Int -> Int -> Int -> Either Int Int
check !f !e !a !b
  | Just s <- unify f (Just e) a b = Right (s + a)
check _ e a b = Left (e + a + b)

{-# SCC value #-}
value :: E -> Int
value e = case e of
  Plus a b -> size a + size b
  Num n -> n
  Neg _ -> 0

size :: E -> Int
size (Plus a b) = size a + size b
size _ = 1

sums :: E -> [Int] -> [Int]
sums e xs = case value e of
  0 -> xs
  n -> n : xs

{-# SCC second #-}
second :: (a, b) -> b
second p = case p of (_, y) -> y

pick :: (Int, [Int]) -> Int -> [Int]
pick p n = n : case second p of
  [] -> [n]
  y : _ -> [y, n]

{-# SCC same #-}
same :: Int -> Int -> Bool
same a b = a == b

both :: Int -> Int -> [Int] -> [Int]
both a b xs = if same a b then a : xs else xs

{-# SCC forced #-}
forced :: [a] -> Int -> Int
forced !xs !n = n + length xs

strictly :: [Int] -> Int -> Maybe Int
strictly !xs !n = Just $! forced xs n
