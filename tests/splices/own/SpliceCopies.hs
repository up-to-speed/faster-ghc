{-# OPTIONS_GHC -O2 #-}
-- Annotations that say of a type how eagerly functions with arguments of it are copied: always, or never because of it.
module SpliceCopies where

import GHC.Exts (SpecConstrAnnotation (..))

data Never = Never Int Int
{-# ANN type Never NoSpecConstr #-}

data Always = Always Int Int
{-# ANN type Always ForceSpecConstr #-}

data Usual = Usual Int Int

newtype Wrapped = Wrapped Never
{-# ANN type Wrapped NoSpecConstr #-}

never :: Never -> Int -> Int
never (Never a b) 0 = a + b
never (Never a b) n = never (Never b (a + n)) (n - 1)

always :: Always -> Int -> [Int]
always (Always a b) 0 = [a, b]
always x@(Always a b) n
  | even n = always (Always b (a + n)) (n - 1)
  | n > 100 = always (Always 1 b) (n - 7)
  | n > 90 = always (Always a 2) (n - 6)
  | n > 80 = always (Always n 3) (n - 5)
  | n > 70 = a : always x (n - 4)
  | otherwise = b : always (Always (a * b) (a - b)) (n - 3)

usual :: Usual -> Int -> [Int]
usual (Usual a b) 0 = [a, b]
usual x@(Usual a b) n
  | even n = usual (Usual b (a + n)) (n - 1)
  | n > 100 = usual (Usual 1 b) (n - 7)
  | n > 90 = usual (Usual a 2) (n - 6)
  | n > 80 = usual (Usual n 3) (n - 5)
  | n > 70 = a : usual x (n - 4)
  | otherwise = b : usual (Usual (a * b) (a - b)) (n - 3)

both :: Maybe Never -> Usual -> Int -> Int
both (Just (Never a b)) (Usual c d) 0 = a + b + c + d
both Nothing (Usual c d) 0 = c - d
both (Just (Never a b)) (Usual c d) n = both (Just (Never b c)) (Usual d a) (n - 1)
both Nothing (Usual c d) n = both (Just (Never n c)) (Usual d n) (n - 1)

wrapped :: Wrapped -> Int -> Int
wrapped (Wrapped (Never a b)) 0 = a - b
wrapped (Wrapped (Never a b)) n = wrapped (Wrapped (Never b (a * n))) (n - 1)

shared :: Never -> Int -> Int
shared x@(Never a _) n = go x n
  where
    go (Never p q) 0 = p + q + a
    go y@(Never p q) k
      | odd k = go y (k - 1)
      | otherwise = go (Never q p) (k - 2)
