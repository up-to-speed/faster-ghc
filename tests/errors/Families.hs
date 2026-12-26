{-# LANGUAGE TypeFamilies, DataKinds, UndecidableInstances #-}
module Families where

import Data.Kind (Type)
import GHC.TypeLits

type family Element c where
  Element [a] = a
  Element (Maybe a) = a

data Nat' = Z | S Nat'

type family Plus (a :: Nat') (b :: Nat') :: Nat' where
  Plus 'Z b = b
  Plus ('S a) b = 'S (Plus a b)

data Vec (n :: Nat') a where
  Nil :: Vec 'Z a
  (:>) :: a -> Vec n a -> Vec ('S n) a

infixr 5 :>

firstOf :: Vec ('S n) a -> a
firstOf (x :> _) = x

append :: Vec n a -> Vec m a -> Vec (Plus n m) a
append Nil ys = ys
append (x :> xs) ys = x :> append ys xs

none :: Int
none = firstOf Nil

element :: Element Int
element = 'c'

char :: Element [Int]
char = 'c'

class Container f where
  type Item f :: Type
  empty :: f
  insert :: Item f -> f -> f

instance Container [a] where
  type Item [a] = a
  empty = []
  insert = (:)

filled :: Container f => Item f -> f
filled x = insert (Just x) empty

wrong :: [Int]
wrong = insert "a" empty

sized :: KnownNat n => proxy n -> Integer
sized = natVal

unknownSize :: proxy n -> Integer
unknownSize p = natVal p
