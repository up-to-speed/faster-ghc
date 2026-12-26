{-# LANGUAGE Arrows #-}
module Statements2 where

import Control.Arrow

a :: Int -> Int
a = proc x -> do
  rec y <- returnA -< x
  z <- returnA -< y

b :: IO ()
b = do
  rec x <- pure 1
  pure x

c :: [Int]
c = [ x | x <- [1] | y <- [2] ]

d :: Int -> Int
d = proc x -> do

e :: Int -> Int
e x | y <- x, let { z = y } = w

type Q = Int

