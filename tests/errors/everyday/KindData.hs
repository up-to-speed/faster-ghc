{-# LANGUAGE DataKinds, GADTs, KindSignatures, TypeFamilies #-}
module KindData where

import Data.Kind
import GHC.TypeLits

data Nat' = Z | S Nat'

data Vec (n :: Nat') (a :: Type) where
  Nil :: Vec 'Z a
  (:>) :: a -> Vec n a -> Vec ('S n) a

infixr 5 :>

first :: Vec ('S n) a -> a
first (x :> _) = x

bad1 :: Int
bad1 = first Nil

bad2 :: Vec ('S 'Z) Int
bad2 = 1 :> 2 :> Nil

bad3 :: Vec Int Int
bad3 = undefined

append :: Vec n a -> Vec m a -> Vec n a
append Nil ys = ys
append (x :> xs) ys = x :> append xs ys

type family Plus (a :: Nat') (b :: Nat') :: Nat' where
  Plus 'Z b = b
  Plus ('S a) b = 'S (Plus a b)

append2 :: Vec n a -> Vec m a -> Vec (Plus m n) a
append2 Nil ys = ys
append2 (x :> xs) ys = x :> append2 xs ys

sized :: Vec 3 Int
sized = undefined

name :: KnownSymbol s => proxy s -> String
name = symbolVal

used :: String
used = name (undefined :: Maybe 3)
