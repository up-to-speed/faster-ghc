{-# LANGUAGE Haskell2010, KindSignatures #-}
module NoDataKinds where

data Nat = Z | S Nat

data Vec (n :: Nat) a = Nil

type Three = 3

type Name = "name"

x :: Vec 'Z Int
x = Nil
