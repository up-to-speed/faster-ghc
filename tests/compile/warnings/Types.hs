{-# LANGUAGE Haskell2010, DeriveAnyClass, DerivingStrategies, DuplicateRecordFields, FlexibleContexts, FlexibleInstances #-}
{-# LANGUAGE GeneralizedNewtypeDeriving, MultiParamTypeClasses, PatternSynonyms, PolyKinds, StandaloneDeriving, StandaloneKindSignatures #-}
{-# LANGUAGE TypeFamilies, UndecidableInstances, CApiFFI, ConstraintKinds, MagicHash, DeriveDataTypeable, RankNTypes, DataKinds, ScopedTypeVariables, UndecidableSuperClasses #-}
{-# OPTIONS_GHC -Wmissing-local-signatures -Wmonomorphism-restriction -Wpartial-fields -Wredundant-constraints -Wderiving-defaults #-}
{-# OPTIONS_GHC -Wderiving-typeable -Wmissing-kind-signatures -Wmissing-role-annotations -Wredundant-strictness-flags -Wmissing-deriving-strategies #-}
{-# OPTIONS_GHC -Wmissing-exported-signatures -Wmissing-exported-pattern-synonym-signatures -Wall-missed-specialisations -Wambiguous-fields #-}
-- What the type checker warns about.
module Types where

import Data.Kind (Constraint, Type)
import Data.Typeable (Typeable)
import Foreign.C.Types (CInt (..))
import Foreign.Ptr (FunPtr, Ptr)
import GHC.Exts (Int#)

pattern Three = 3

pattern Pair a b = (a, b)

noSignature x = x

restricted = (+)

text = show 1 ++ show (2 ^ 3)

data Strict = Strict !Int Int {-# UNPACK #-} !Int | Loose { onlyHere :: !(Int -> Int), all' :: Int } | Flags { all' :: Int }

data Other = Other { all' :: Int, lonely :: Maybe Int }

type Named = (Int, Int)

class Shape a where
  area, circumference :: a -> Int
  name :: a -> String
  (<+>) :: a -> a -> a
  _hidden :: a
  {-# MINIMAL area, (circumference | name), (<+>) #-}

instance Shape Int where
  area = id

instance Shape Bool where
  area _ = 1
  a <+> b = a && b

class Partial a where
  first, second :: a
  first = second
  {-# MINIMAL second #-}

class Lonely a where
  unnamed :: a
  other :: a
  other = unnamed
  {-# MINIMAL other #-}

instance Partial Int

redundant :: (Eq a, Ord a, Show b) => a -> a -> b -> Bool
redundant x y _ = x == y || x < y

unneeded :: forall a. (Num a, Show a) => a -> String
unneeded = show

instance (Eq a, Show a) => Partial [a] where
  second = []

newtype Count = Count Int deriving (Eq, Typeable, Partial)

newtype Size = Size Int
  deriving newtype (Eq, Ord)
  deriving stock Show

deriving instance Ord Count

simplify :: Eq [a] => a -> a -> Bool
simplify x y = [x] == [y]

update :: Other -> Other
update r = (r :: Other) { all' = 1 }

make :: Other
make = Other { all' = 1 }

make2 :: Strict
make2 = Loose { onlyHere = id }

type family Fam a where
  Fam Int = Bool
  Fam a = Char
  Fam Bool = Int

type Closed :: Type -> Type
type family Closed a where { Closed Int = Bool }

foreign import ccall "math.h sin" csin :: Double -> Double
foreign import ccall "&free" finalizer :: FunPtr (Ptr () -> IO ())
foreign import ccall "free" notAPointer :: FunPtr (Ptr () -> IO ())
foreign import stdcall "abs" stdabs :: CInt -> CInt

specialised :: Int -> Int
specialised x = x
{-# SPECIALISE specialised :: Int -> Int #-}

data Boxed a (f :: Type -> Type) = Boxed a (f a)

data Bare = Bare !Int# {-# UNPACK #-} !(Int -> Int) {-# UNPACK #-} Int

class (Constraint' a) => Loop a
type Constraint' :: Type -> Constraint
type Constraint' a = ()

local' :: Int -> (Int, Bool)
local' n = let pair x = (x, x) in (fst (pair 'c') `seq` n, fst (pair True))
