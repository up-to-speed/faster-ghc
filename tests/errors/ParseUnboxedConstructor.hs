{-# LANGUAGE MagicHash, UnboxedTuples #-}
module ParseUnboxedConstructor where

data Two# a b = (# a, b #)
