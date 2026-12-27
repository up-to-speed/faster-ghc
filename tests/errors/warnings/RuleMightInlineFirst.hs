module RuleMightInlineFirst where

f, g, h :: Int -> Int
f x = x
g x = x
{-# INLINE g #-}
h x = x
{-# NOINLINE h #-}

{-# RULES "f" forall x. f x = 1 #-}
{-# RULES "g" forall x. g x = 1 #-}
{-# RULES "h" forall x. h x = 1 #-}
