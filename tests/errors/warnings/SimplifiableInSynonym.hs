{-# LANGUAGE FlexibleContexts, Haskell2010, RankNTypes #-}
module SimplifiableInSynonym where

class C a where c :: a -> Int

type R = C [Int] => Int

-- Here the instance below isn't known yet.
data D = D R

class Z a where z :: a -> D

instance Z a => C [a] where c _ = 0

f :: R -> Int
f _ = 1

g :: R -> Int
g _ = 2
