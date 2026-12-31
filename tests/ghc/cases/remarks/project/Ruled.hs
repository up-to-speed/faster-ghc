module Ruled where

twice :: Int -> Int
twice n = n + n
{-# NOINLINE twice #-}

{-# RULES "twice of nothing" twice 0 = 0 #-}
