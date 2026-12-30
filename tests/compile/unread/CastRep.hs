{-# LANGUAGE DataKinds, MagicHash, PolyKinds, StandaloneKindSignatures, TypeFamilies, UnboxedTuples #-}
-- A type family whose result has a representation that depends on its argument. One result is a synonym that nothing here needs.
module CastRep where

import Data.Kind (Type)
import GHC.Exts
import GHC.ForeignPtr (ForeignPtrContents)

type Unpacked = (# Int#, Addr#, ForeignPtrContents #)

type RepOf :: Type -> RuntimeRep
type family RepOf a where
  RepOf Int = 'IntRep
  RepOf [a] = 'TupleRep '[ 'IntRep, 'AddrRep, 'BoxedRep 'Lifted]

type Opened :: forall (a :: Type) -> TYPE (RepOf a)
type family Opened a where
  Opened Int = Int#
  Opened [a] = Unpacked

type Holder :: forall r. TYPE r -> Type
data Holder a = Holder Int

class Input a where
  start :: a -> Holder (Opened a)

instance Input Int where
  start = Holder

instance Input [a] where
  start = Holder . length

size :: forall (r :: RuntimeRep) (a :: TYPE r). Holder a -> Int
size (Holder n) = n

again :: Holder (a :: TYPE ('TupleRep '[ 'IntRep, 'AddrRep, 'BoxedRep 'Lifted])) -> Holder a
again (Holder n) = Holder (n + 1)
