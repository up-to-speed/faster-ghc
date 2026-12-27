-- needs: BootTypes.hs-boot BootTypesUser.hs
{-# LANGUAGE RoleAnnotations, TypeFamilies, FunctionalDependencies, TypeFamilyDependencies, GADTs, DefaultSignatures #-}
module BootTypes where
import BootTypesUser

data Kinded a b = Kinded
data Roles a b = Roles a
data Count = One | Two | Three
data Names = First | Third Int
data Strict = Strict Int !Bool
data Fields = Fields { size :: Int, height :: Int }
data Args a = Args a [a]
data Fixed a = (:+:) a a
newtype Wrapped = Wrap { unwrap :: Int }
newtype Data = Data Int
data Newtype = Newtype Int
type Synonym a = Maybe a
type Same = Int
data Open a = Open
type family Closed a where
  Closed Int = Bool
  Closed Bool = Char
type family Injective a = r
type family Family a
class Methods a where
  same :: a -> Int
  another :: a -> Int
class Fewer a where
  only :: a
  more :: a
class Show a => Super a where
  above :: a
class Deps a b | b -> a where
  depends :: a -> b
class Default a where
  usual :: a -> a
  signed :: a -> Int
  signed = const 1
class Minimal a where
  left, right :: a -> Int
  left = right
  right = left
  {-# MINIMAL left | right #-}
class Assoc a where
  type Part a
  type Part a = Bool
  type Rest a
  type Rest a = Char
  part :: a -> Part a
class Abstract a where
  hidden :: a
data Gadt a where
  IntCase :: Int -> Gadt a
  Pair :: { one :: a, two :: b } -> Gadt (b, a)
data Exists = forall a. Eq a => Exists a
type Partial = []
data (Ordinary a) = Ordinary !a
