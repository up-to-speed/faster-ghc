module OverlappingNotMoreSpecific where

class C a b where
  c :: a -> b -> Int

instance {-# OVERLAPPING #-} C Int b where
  c _ _ = 1

instance {-# OVERLAPPING #-} C a Int where
  c _ _ = 2

f :: Int
f = c (1 :: Int) (2 :: Int)
