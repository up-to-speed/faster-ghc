module RuleBindersNotOnLHS where

f :: Int -> Int
f x = x
{-# NOINLINE f #-}

{-# RULES "f" forall x y. f x = y #-}
