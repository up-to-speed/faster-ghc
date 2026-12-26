{-# LANGUAGE MonoLocalBinds #-}
-- | A pattern without variables counts as closed: it is generalised, whatever it mentions.
module NoBinders where

import Data.Ix (Ix, rangeSize)

size :: Ix i => (i, i) -> Int
size r = 0
  where
    _ = rangeSize r
    n = rangeSize r
