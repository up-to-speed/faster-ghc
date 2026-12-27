module ParseErrorOnInput where

f :: Int -> Int
f x = x
{-# NOINLINE f #-}

{-# RULES "f" forall family. forall x. f x = x #-}
