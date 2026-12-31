{-# LANGUAGE TypeFamilies #-}
-- Used by Numbered.hs. The unfolding of `numberOf` casts the first field: its type comes from three equations.
module Spans where

data Located l e = L l e

data Span a = Span Int a

data NameNote = NameNote

type NameSpan = Span NameNote

type family Note a

type family Rec p a

data Tree

data Name = Name Int

type instance Rec Tree a = Located (Note a) a

type instance Note Name = NameSpan

data Binding p = Binding (Rec p Name) Int

numberOf :: Binding Tree -> Int -> Int
numberOf (Binding (L _ (Name n)) k) m = n * m + k
