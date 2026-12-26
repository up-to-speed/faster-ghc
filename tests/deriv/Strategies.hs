{-# LANGUAGE DerivingVia, DerivingStrategies, DeriveAnyClass, DefaultSignatures, StandaloneDeriving, GeneralizedNewtypeDeriving, DeriveGeneric, DeriveTraversable, DeriveDataTypeable, TypeFamilies, MultiParamTypeClasses, FlexibleContexts, FlexibleInstances, UndecidableInstances, PartialTypeSignatures, KindSignatures, PolyKinds, DataKinds, GADTs, ScopedTypeVariables, RankNTypes, FunctionalDependencies #-}
module Strategies where

import Data.Data (Data)
import Data.Ix (Ix)
import Data.Kind (Type)
import Data.Monoid (Sum (..), Any (..))
import GHC.Generics (Generic, Generic1)

data Color = Red | Green | Blue deriving (Eq, Ord, Show, Read, Enum, Bounded, Ix, Data, Generic)

data Tree a = Leaf | Node { left :: Tree a, value :: a, right :: Tree a }
  deriving (Eq, Ord, Show, Read, Functor, Foldable, Traversable, Generic, Generic1, Data)

data Pair a b = a :*: b | Pair { first :: a, second :: Maybe b } deriving stock (Eq, Show)
infixr 5 :*:

data Fix f = In (f (Fix f))
deriving instance Eq (f (Fix f)) => Eq (Fix f)
data Two a b = Two a [b]
deriving instance _ => Show (Two a b)

data Comp f g a = Comp (f (g a)) deriving (Functor, Foldable)

newtype Age = Age Int deriving newtype (Num, Eq, Ord, Show) deriving stock (Read)

newtype Total = Total Int deriving (Semigroup, Monoid) via (Sum Int)

newtype State s a = State (s -> (a, s)) deriving Functor

newtype Wrap m a = Wrap (m a) deriving (Functor, Applicative, Monad)

class Describe a where
  describe :: a -> String
  default describe :: Show a => a -> String
  describe = show
  other :: a -> Int
  other _ = 3

data Thing a = Thing a | NoThing deriving (Show, Describe)

data family Vec a
data instance Vec Int = VInt Int | VNone deriving (Eq, Show)
newtype instance Vec (Maybe a) = VMaybe [a] deriving (Eq, Ord)

data Exp :: Type -> Type where
  Lit :: Int -> Exp Int
  If :: Exp Bool -> Exp a -> Exp a -> Exp a
deriving instance Show (Exp a)

class Monad m => MonadLog w m | m -> w where
  logIt :: w -> m ()

newtype App a = App (IO a) deriving newtype (Functor, Applicative, Monad)
instance MonadLog Int IO where logIt _ = return ()
deriving newtype instance MonadLog Int App

data Proxy' (a :: k) = Proxy' deriving (Eq, Show, Functor, Generic)

class Container f where
  type Elem f
  empty :: f
  insert :: Elem f -> f -> f
instance Container [a] where
  type Elem [a] = a
  empty = []
  insert = (:)
newtype Stack a = Stack [a] deriving newtype Container

data Empty deriving (Eq, Show)
data Strict = Strict !Int {-# UNPACK #-} !Double deriving (Eq, Ord, Show)
