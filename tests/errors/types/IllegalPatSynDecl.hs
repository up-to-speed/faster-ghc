{-# LANGUAGE PatternSynonyms #-}

module IllegalPatSynDecl where

f :: Int -> Int
f x = x
  where
    pattern P y = Just y
