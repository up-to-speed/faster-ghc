{-# LANGUAGE MagicHash, UnboxedTuples, BangPatterns, NoMonomorphismRestriction, NoMonoLocalBinds #-}
module UnliftedBindings where

import GHC.Exts
import GHC.Ptr (Ptr (..), plusPtr)

recursive :: Int
recursive = let x = 3# +# y
                y = x
            in I# y

polymorphic len = \address ->
    let end@(Ptr raw) = Ptr address `plusPtr` len
    in end

lazy :: (Bool, (Bool, Int)) -> Char
lazy pair = 'a'
  where
    !(b, ~(c, I# x)) = pair

lazyArgument :: (Int, Double) -> Int
lazyArgument ~(I# n, D# d) = 0
