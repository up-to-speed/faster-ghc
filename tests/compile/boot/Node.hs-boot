{-# LANGUAGE RoleAnnotations, TypeFamilies, KindSignatures #-}
module Node where

import Data.Kind (Type, Constraint)

-- Only that they exist
data Node (a :: Type)
type role Node representational
class Known (a :: Type)
type family Elem c

-- Written out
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
size, height :: Node a -> Int
start :: Node Colour

instance Show a => Show (Node a)
instance Eq Colour
instance Shape Colour
instance Functor Node
