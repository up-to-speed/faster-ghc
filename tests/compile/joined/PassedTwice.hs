{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE MagicHash #-}
-- | Two such calls
module PassedTwice where

import GHC.Exts (Int (..), Int#)
import Unknown
import Wrap1
import Wrap2
import Wrap3

run :: (N1 -> Int# -> IO ()) -> (N2 -> Int# -> N3 -> IO ()) -> Shown -> [(Int, Int)] -> IO ()
run k l shown = go
  where
    go [] = return ()
    go ((I# a, b) : rest) = do
      k n1 a
      l n2 a n3
      go rest
