{-# LANGUAGE Safe #-}

module UserDefinedRuleIgnored where

f :: Int -> Int
f x = x
{-# NOINLINE f #-}

{-# RULES "f" forall x. f x = 1 #-}
