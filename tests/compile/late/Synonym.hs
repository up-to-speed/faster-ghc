{-# LANGUAGE GADTs #-}
-- | As in "Strict", but the field's type is a synonym. That has a kind of its own, so GHC doesn't look at what it stands for.
module Synonym where

type Function a = a -> Int
type Pair a = (a, a)

data Named a where
  Named :: !(Function a) -> !(Maybe a) -> Named b
  Twice :: !(Pair a) -> Named b
  Other :: !(Maybe a) -> Named a

named :: Named a -> Int
named s = case s of
  Other _ -> 1
  Named _ _ -> 2
  Twice _ -> 3
