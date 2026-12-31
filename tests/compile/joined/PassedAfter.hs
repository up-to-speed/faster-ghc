{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE MagicHash #-}
-- | Such a call after a direct one
module PassedAfter where

import GHC.Exts (Int (..), Int#)
import Known
import Unknown
import Wrap1
import Wrap2
import Wrap3

run :: (N1 -> Int# -> IO ()) -> Shown -> [(Int, Int)] -> IO ()
run k shown = go
  where
    go [] = return ()
    go ((I# a, b) : rest) = do
      fast2 shown b n2
      k n1 a
      go rest
