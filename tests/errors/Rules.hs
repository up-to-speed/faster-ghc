module Rules where

import Data.List (sort)

f, g :: Int -> Int
f x = x
g x = x
{-# NOINLINE f #-}
{-# NOINLINE g #-}

{-# RULES
"one" forall x y. f x = g x
"two" forall x. h x = f x
"three" forall f. f 1 = 2
"four" forall x. f x = z
"five" 1 = f 2
"one" forall x. f (g x) = x
  #-}

{-# DEPRECATED f, nothing "no" #-}
{-# DEPRECATED f "again" #-}
{-# WARNING in "x-foo" g "careful" #-}
{-# WARNING in "foo" g "careful" #-}
{-# ANN f missing #-}
{-# ANN module notThere #-}
{-# ANN type T 1 #-}
{-# ANN k 1 #-}
{-# COMPLETE P, Just #-}
{-# SPECIALISE m :: Int #-}
{-# SPECIALISE instance Show Foo #-}
{-# SCC f #-}
{-# SCC l #-}
