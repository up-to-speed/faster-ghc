{-# LANGUAGE ParallelListComp, TransformListComp, MonadComprehensions, ApplicativeDo #-}
module Zipping where

a :: [Int] -> [Char] -> [(Int, Char)]
a xs ys = [(x, y) | x <- xs | y <- ys, x > 3]

b :: Maybe Int
b = [x + y | x <- Just 1, y <- [2]]

c :: Applicative f => f Int -> f Int -> f Int
c p q = do
  x <- p
  y <- q
  let z = x + y
  pure (z * 2)

d :: Applicative f => f Int -> (Int -> f Int) -> f Int
d p q = do
  x <- p
  y <- q x
  pure (x + y)
