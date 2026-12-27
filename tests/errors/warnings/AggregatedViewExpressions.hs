-- flags: -ddump-view-pattern-commoning
{-# LANGUAGE ViewPatterns #-}

module AggregatedViewExpressions where

f :: Int -> Int
f (even -> True) = 1
f (odd -> True) = 2
f _ = 3
