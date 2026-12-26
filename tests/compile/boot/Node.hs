{-# LANGUAGE RoleAnnotations, TypeFamilies, KindSignatures, UndecidableInstances #-}
-- | A module that others need before it is compiled.
module Node where

import Data.Kind (Type)
import Deep.Walk

data Node (a :: Type) = Leaf | Fork (Node a) a (Node a) deriving Functor
type role Node representational
class Known (a :: Type) where known :: a -> String
type family Elem c
type instance Elem [a] = a

data Colour = Red | Green { depth :: Int, shade :: !Bool } | forall a. Show a => Other a
newtype Wrap f a = Wrap { unwrap :: f a }
type Pair a = (a, Wrap Maybe a)
class Eq a => Shape a where
  type Side a :: Type
  area :: a -> Side a
  corners, around :: a -> [b] -> Int
type family Next a where
  Next Int = Bool
  Next (Maybe a) = Next a
  Next a = a

infixr 5 `cons`
infixl 1 :+
data Sum a b = a :+ b

cons :: a -> Node a -> Node a
cons x Leaf = Fork Leaf x Leaf
cons x (Fork l y r) = Fork (x `cons` l) y r

size, height :: Node a -> Int
size n = case n of { Leaf -> 0; Fork l _ r -> size l + 1 + size r }
height Leaf = 0
height (Fork l _ r) = 1 + max (height l) (height r)

start :: Node Colour
start = Red `cons` Green { depth = 3, shade = True } `cons` Other 'c' `cons` Leaf

instance Show a => Show (Node a) where
  show Leaf = "."
  show n@(Fork l x r) = "(" ++ show l ++ " " ++ show x ++ " " ++ show r ++ " " ++ walk n ++ ")"
instance Eq Colour where
  Red == Red = True
  Green a b == Green c d = a == c && b == d
  Other a == Other b = show a == show b
  _ == _ = False
instance Shape Colour where
  type Side Colour = Int
  area = total
  corners c xs = total c * length xs
  around c = corners c . map Just
instance Known Colour where known c = seen (Just c)
