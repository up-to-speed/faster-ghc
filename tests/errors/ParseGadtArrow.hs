{-# LANGUAGE LinearTypes, UnicodeSyntax #-}
module ParseGadtArrow where

data R p where
  D1 :: { d1 :: Int } %1 -> R p
  Dp :: { dp :: Int, dq :: Bool } %p -> R p
  Dl :: { dl :: Int } ⊸ R p
  Dn :: { dn :: Int } -> R p
