{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE MagicHash #-}
-- | The same where an unboxed argument stands between the others
module PassedGap where

import GHC.Exts (Int (..), Int#)
import Unknown
import Wrap1
import Wrap2
import Wrap3

run :: (N1 -> Int# -> N2 -> IO ()) -> Shown -> [(Int, Int)] -> IO ()
run k shown = go
  where
    go [] = return ()
    go ((I# a, b) : rest) = do
      k n1 a n2
      go rest
