{-# LANGUAGE CPP #-}
-- | A function of more than a megabyte: a branch from its start to its end needs a second jump to get there.
module Far (far) where

#define TEN(t) t t t t t t t t t t
#define HUNDRED(t) TEN(t) TEN(t) TEN(t) TEN(t) TEN(t) TEN(t) TEN(t) TEN(t) TEN(t) TEN(t)
#define DIGITS(v, t) case v of { 0 -> t; 1 -> t; 2 -> t; 3 -> t; 4 -> t; 5 -> t; 6 -> t; 7 -> t; 8 -> t; 9 -> t; 10 -> t; 11 -> t; 12 -> t; 13 -> t; _ -> far y z x }
#define CASES(t) DIGITS(y, t)
#define ALL(t) DIGITS(x, t)

data K = K HUNDRED(Int)

far :: Int -> Int -> Int -> K
far x y z = ALL(CASES(DIGITS(z, K HUNDRED(y))))
