module UselessSpecialiseForNoInlineFunction where

double :: Num a => a -> a
double x = x + x
{-# NOINLINE double #-}
{-# SPECIALISE double :: Int -> Int #-}
