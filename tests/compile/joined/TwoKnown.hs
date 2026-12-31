{-# OPTIONS_GHC -O #-}
-- | Two direct calls in a row
module TwoKnown where

import Known
import Unknown
import Wrap1
import Wrap2
import Wrap3

run :: Shown -> [(Int, Int)] -> IO ()
run shown = go
  where
    go [] = return ()
    go ((a, b) : rest) = do
      fast1 shown a n1
      fast2 shown b n2
      go rest
