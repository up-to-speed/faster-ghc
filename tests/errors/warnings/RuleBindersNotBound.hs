{-# LANGUAGE FlexibleContexts #-}

module RuleBindersNotBound where

f :: a -> a -> Bool
f _ _ = True
{-# NOINLINE f #-}

g :: Ord a => a -> a -> Bool
g = (<)

{-# RULES "f/g" forall (x :: a) y. f (x :: Ord a => a) y = g x y #-}
