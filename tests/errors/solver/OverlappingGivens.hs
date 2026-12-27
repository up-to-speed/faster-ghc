module OverlappingGivens where

class C a where
  c :: a -> Int

instance {-# OVERLAPPABLE #-} C a where
  c _ = 1

f :: C b => b -> Int
f x = c x + c (read "1")
