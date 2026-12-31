{-# OPTIONS_GHC -O #-}
-- | A call with more arguments than there are registers
module ManyUnknown where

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
      many shown a b a b n1 n2 n3
      go rest
