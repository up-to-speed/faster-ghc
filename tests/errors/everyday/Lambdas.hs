{-# LANGUAGE LambdaCase, MultiWayIf, BlockArguments #-}
module Lambdas where

a :: Maybe Int -> String
a = \case
  Just n -> n
  Nothing -> "none"

b :: Int -> Int -> Int
b = \case
  0 -> 1
  n -> n

c :: Int -> String
c n = if
  | n > 3 -> "big"
  | n -> "small"

d :: IO ()
d = mapM_ print do
  x <- [1, 2]
  putStrLn x

e :: Maybe Int -> Maybe Int -> Int
e = \cases
  (Just x) (Just y) -> x + y
  Nothing -> 0

f = \x y -> x y (\z -> z x)

g :: Int -> Int
g = \(Just x) -> x
