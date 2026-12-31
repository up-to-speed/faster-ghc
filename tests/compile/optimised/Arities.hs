{-# OPTIONS_GHC -O2 -fno-do-lambda-eta-expansion #-}
-- | All calls of `next` have two arguments, so GHC's analysis of the calls gives it the arity 2. It gets no second lambda, however, and the simplifier uses the analysis
-- only once: something else in the module changes in that round, and in the next one the arity is 1 again. Its demand on the dictionary shows which one it was.
module Arities (Series (..), multiply) where

newtype Series a = Series [a]

multiply :: Num a => Series a -> Series a -> Series a
multiply (Series as) (Series bs) = Series (rows [1] as bs)
  where
    rows _ _ [] = []
    rows ps as bs = head ps : case as of
      [] -> rest (next ps) bs
      a : as -> rows (1 : ps) as bs
    rest _ [_] = []
    rest ps (_ : bs) = head ps : rest (next ps) bs
    next xs = zipWith (+) xs (tail xs) ++ [1]
