{-# LANGUAGE RecursiveDo, ParallelListComp, TransformListComp, ImplicitParams #-}
module Statements where

import Data.List

last1 :: IO ()
last1 = do
  let x = 1
  y <- pure 2

last2 :: IO ()
last2 = do
  print 1
  let y = 2

empty1 :: IO ()
empty1 = do

later :: [Int]
later = [x | x <- [1], y <- z | x <- [2], q <- [3] | q <- [3], x <- [4]]

m :: IO Int
m = mdo
  let ?x = 3
  a <- pure b
  b <- pure 2
  pure a
