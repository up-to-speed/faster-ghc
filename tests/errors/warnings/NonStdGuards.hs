{-# LANGUAGE Haskell98 #-}

module NonStdGuards where

f :: Maybe Int -> Int
f m
  | Just x <- m = x
  | otherwise = 0
