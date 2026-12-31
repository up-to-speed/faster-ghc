{-# OPTIONS_GHC -O #-}
-- | A direct call, then one through the runtime system
module KnownFirst where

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
      slow2 shown b n2
      plain shown a
      go rest
