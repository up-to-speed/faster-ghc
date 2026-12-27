module InvalidRuleActivationMarker where

f :: Int -> Int
f x = x
{-# NOINLINE f #-}

{-# RULES "f" [+1] forall x. f x = x #-}
