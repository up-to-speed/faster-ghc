{-# LANGUAGE BangPatterns #-}
{-# OPTIONS_GHC -Wall -F -pgmF ./same #-}
module Things (thing) where

thing :: Int -> Int
thing !n = n * SEVEN
