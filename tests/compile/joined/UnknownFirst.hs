{-# OPTIONS_GHC -O #-}
-- | A call through the runtime system, then a direct one
module UnknownFirst where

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
      slow1 shown a n1
      fast2 shown b n2
      go rest
