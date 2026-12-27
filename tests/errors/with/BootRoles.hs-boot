{-# LANGUAGE Haskell2010, RankNTypes, KindSignatures, ConstraintKinds, MultiParamTypeClasses, TypeOperators #-}
module BootRoles where
import Data.Kind
data Abstract a
data Phantom a
data Higher (f :: Type -> Type) a
data Nominal a
type Rank = forall a. a -> a
type C a = (Show a, Eq a)
class Empty a
class Multi a b where
  convert :: a -> b
  (<~>) :: a -> b -> (a, b)
data a :*: b = a :*: b
data Unpacked = Unpacked {-# UNPACK #-} !Int !Double
