-- needs: BootRoles.hs-boot BootRolesUser.hs
{-# LANGUAGE Haskell2010, RankNTypes, KindSignatures, ConstraintKinds, MultiParamTypeClasses, TypeOperators, TypeFamilies, UndecidableInstances #-}
module BootRoles where
import Data.Kind
import BootRolesUser
data Abstract a = Abstract
data Phantom a = Phantom (F a)
type family F a
newtype Higher f a = Higher (f a)
data Nominal a = Eq a => Nominal a
type Rank = forall a. a -> Int
type C a = (Eq a, Show a)
class Empty a where { filled :: a; filled = undefined }
class Multi a b where
  convert :: b -> a
  (<~>) :: a -> b -> (a, b)
  infix 4 <~>
data a :*: b = (:*:) b a
data Unpacked = Unpacked !Int {-# UNPACK #-} !Double
