{-# LANGUAGE UnicodeSyntax #-}
-- With UnicodeSyntax, the symbol is the word `forall`, which outside of types is a name like others.
module ForallName where

forall :: Int -> Int
forall x = x + 1

poly :: ∀ a. a -> a
poly x = x

use :: Int
use = (∀) 1 + forall 2 + ∀ 3
