module NonOverloadedSpecialisePragma where

f :: Int -> Int
f x = x
{-# SPECIALISE f :: Int -> Int #-}
