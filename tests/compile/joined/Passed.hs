{-# OPTIONS_GHC -O2 #-}
-- | A call of an argument with more arguments than one function of the runtime system takes
module Passed where

import Unknown
import Wrap1
import Wrap2
import Wrap3

run :: (Shown -> Int -> Int -> Int -> Int -> N1 -> N2 -> N3 -> IO ()) -> Shown -> [(Int, Int)] -> IO ()
run k shown = go
  where
    go [] = return ()
    go ((a, b) : rest) = do
      k shown a b a b n1 n2 n3
      go rest
