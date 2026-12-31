{-# OPTIONS_GHC -O #-}
-- | Calls functions whose unfoldings hold a cast by the newtypes of "Stamps".
module Sealing (first, second) where

import Stamps

first :: Int -> [Int] -> [[Int]]
first n = case swapped n of
  (m, _) -> map (\x -> map (* x) m)

second :: Int -> [Int] -> [[Int]]
second n = case marks n of
  (_, m) -> map (\x -> map (+ x) m)
