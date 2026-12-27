{-# LANGUAGE RoleAnnotations, TypeFamilies, FunctionalDependencies, TypeFamilyDependencies, GADTs, DefaultSignatures #-}
module BootTypes where

data Kinded a
data Roles a b
type role Roles nominal phantom
data Count = One | Two
data Names = First | Second Int
data Strict = Strict !Int Bool
data Fields = Fields { size :: Int, weight :: Int }
data Args a = Args a (Maybe a)
data Fixed a = a :+: a
newtype Wrapped = Wrapped { unwrap :: Int }
data Data = Data Int
newtype Newtype = Newtype Int
type Synonym a = [a]
type Same = Int
type family Open a
type family Closed a where
  Closed Int = Bool
  Closed Bool = Int
  Closed Char = ()
type family Injective a = r | r -> a
data family Family a
class Methods a where
  same :: a -> a
  other :: a -> Int
  third :: a
class Fewer a where
  only :: a
class Eq a => Super a where
  above :: a
class Deps a b | a -> b where
  depends :: a -> b
class Default a where
  usual :: a -> a
  usual = id
  signed :: a -> Int
  default signed :: Show a => a -> Int
  signed = length . show
class Minimal a where
  left, right :: a -> Int
  left = right
  right = left
  {-# MINIMAL left #-}
class Assoc a where
  type Part a
  type Rest a
  type Rest a = Int
  part :: a -> Part a
class Abstract a
data Gadt a where
  IntCase :: Int -> Gadt Int
  Pair :: { one :: a, two :: b } -> Gadt (a, b)
data Exists = forall a. Show a => Exists a
type Partial = Maybe
data (Ordinary a) = Ordinary a
