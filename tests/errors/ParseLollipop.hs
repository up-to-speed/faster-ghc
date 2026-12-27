{-# LANGUAGE UnicodeSyntax, GADTs #-}
module ParseLollipop where

type T a = a ⊸ a

f :: a ⊸ (a -> b) ⊸ b
f x g = g x

data G a where
  G :: a ⊸ Int ⊸ G a
