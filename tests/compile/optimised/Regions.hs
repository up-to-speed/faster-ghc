{-# OPTIONS_GHC -O #-}
{-# LANGUAGE TypeFamilies, MagicHash, UnboxedTuples #-}
-- | `sizeOf` has in its unfolding a `case` of something with a cast, and the coercion uses the instance below.
module Regions where

import Control.Monad.ST (ST)
import Data.Kind (Type)
import GHC.Exts (Int (I#), MutableArray#, RealWorld, newArray#, runRW#, sizeofMutableArray#)

type family Region (m :: Type -> Type)
type instance Region (ST s) = s

data Cells s a = Cells (MutableArray# s a) Int

{-# OPAQUE make #-}
make :: Int -> Cells (Region (ST RealWorld)) Char
make n = case runRW# (newArray# 3# 'a') of (# _, m #) -> Cells m n

-- | Too big for whoever calls it: its unfolding is only read there, not taken.
sizeOf :: Int -> Int -> Int
sizeOf j k = case (make j :: Cells RealWorld Char) of
    Cells m n -> if n > k then I# (sizeofMutableArray# m) + n else if n > 2 * k then g (n * k) (k - 1) + g n 3 else if k == 77 then g k k * 5 else g (g k n) (g n k) + k
  where g a b = (a * 3 + b * 7 - 2) `div` (b * b + a + 11) + (b `mod` (a * a + 1))
