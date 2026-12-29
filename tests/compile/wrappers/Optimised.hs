{-# OPTIONS_GHC -O #-}
{-# LANGUAGE MagicHash, UnboxedTuples #-}
-- | Takes functions of GHC.PrimopWrappers. GHC knows their names from the start, but nothing else about them: that is in the interface file.
module Optimised (same, next, both, Cell (..), new) where

import GHC.Exts (Int (..), Int#, MutVar#, RealWorld, isTrue#)
import qualified GHC.PrimopWrappers as W
import GHC.IO (IO (..))

same :: Int -> Int -> Bool
same (I# a) (I# b) = isTrue# (a W.==# b)

next :: Int -> Int
next (I# a) = I# (a W.+# 1#)

-- Not applied to anything
both :: [Int# -> Int# -> Int#] -> Int
both fs = length ((W.+#) : (W.-#) : fs)

data Cell a = Cell (MutVar# RealWorld a)

new :: a -> IO (Cell a)
new x = IO (\s -> case W.newMutVar# x s of (# t, v #) -> (# t, Cell v #))
