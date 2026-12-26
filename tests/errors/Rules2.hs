module Rules2 where

f, g :: Int -> Int
f x = x
g x = x
{-# NOINLINE f #-}

{-# RULES
"two" forall x. h x = f x
  #-}
{-# DEPRECATED f, nothing "no" #-}
{-# DEPRECATED f "again" #-}
{-# WARNING in "x-foo" g "careful" #-}
{-# WARNING in "foo" f "careful" #-}
{-# WARNING g "careful" #-}
{-# ANN f missing #-}
{-# ANN module notThere #-}
{-# ANN type T 1 #-}
{-# ANN k 1 #-}
{-# COMPLETE P, Just #-}
{-# SPECIALISE m :: Int #-}
{-# SPECIALISE instance Show Foo #-}
{-# SCC f #-}
{-# SCC l #-}
