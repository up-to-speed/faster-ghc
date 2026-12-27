{-# LANGUAGE GADTs #-}

module InaccessibleCode where

data T a where
  I :: T Int
  B :: T Bool

f :: T Int -> Int
f I = 1
f B = 2
