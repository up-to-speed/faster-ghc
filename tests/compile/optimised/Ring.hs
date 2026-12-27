{-# OPTIONS_GHC -O #-}
module Ring (Ring(..), turns, spread) where

import Link

data Ring = Ring [Link] !Int

turns :: Ring -> Int -> Int
turns (Ring ls k) n
  | n <= 0 = k
  | otherwise = total ls + turns (Ring ls (k + n)) (n `div` 2)

spread :: Ring -> (Int, Int)
spread (Ring ls k) = go ls k 0
  where
    go [] lo hi = (lo, hi)
    go (Link s _ : rest) lo hi = go rest (min lo s) (max hi s)
