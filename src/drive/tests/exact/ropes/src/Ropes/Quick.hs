{-# OPTIONS_GHC -O2 #-}
-- | A module that is optimized in a project that isn't.
module Ropes.Quick (Load (..), heaviest, mean) where

import Data.List (foldl')

data Load = Load { weight :: !Double, height :: !Int }

-- | Nobody makes the pairs.
mean :: [Double] -> Double
mean l = total / fromIntegral n
  where (total, n) = foldl' (\(t, k) x -> (t + x, k + 1)) (0, 0 :: Int) l

heaviest :: [Load] -> Maybe Load
heaviest [] = Nothing
heaviest (x : xs) = Just (go x xs)
  where
    go best [] = best
    go best (y : ys)
      | weight y > weight best = go y ys
      | otherwise = go best ys
