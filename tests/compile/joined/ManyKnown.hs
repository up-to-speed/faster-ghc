{-# OPTIONS_GHC -O #-}
-- | A direct call that puts arguments on the stack
module ManyKnown where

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
      fmany shown a b a b n1 n2 n3
      go rest
