{-# LANGUAGE TemplateHaskell, TypeFamilies, GADTs, DataKinds, PolyKinds, DerivingVia, DeriveAnyClass, DerivingStrategies, StandaloneDeriving, FunctionalDependencies, PatternSynonyms,
  ViewPatterns, DefaultSignatures, StandaloneKindSignatures, RoleAnnotations, TypeFamilyDependencies, CApiFFI, ExistentialQuantification, OverloadedStrings,
  UndecidableInstances, TypeData, ScopedTypeVariables #-}
module QuotedDecls where

import Language.Haskell.TH hiding (Type)
import Data.Kind (Type, Constraint)
import Data.Coerce

d1 :: Q [Dec]
d1 = [d|
  data T a = A { ta :: !Int, tb, tc :: a } | B {-# UNPACK #-} !Int a | a :+: a | forall b. Show b => E b
    deriving (Eq, Show)
  newtype N a = N { unN :: [a] } deriving stock (Show) deriving newtype (Eq, Ord)
  type S a b = (a, b)
  class (Show a) => C a b | a -> b, b -> a where
    type F a :: Type
    type F a = Int
    data G a
    m1 :: a -> b
    m1 = undefined
    m2 :: Ord c => c -> a -> b
    default m2 :: (Eq c) => c -> a -> b
    m2 _ = m1
    {-# INLINE m1 #-}
    infixr 3 `m1`
  instance {-# OVERLAPPING #-} C Int Bool where
    type F Int = Char
    data G Int = GI Int | GJ
    m1 x = x > 0
  type family H a b where
    H Int b = b
    H a a = Maybe a
  type family I a = r | r -> a
  data family J a
  data instance J Int = JI { ji :: Int }
  newtype instance J Bool = JB Bool
  type instance I Int = Bool
  data GT a where
    G1, G2 :: Int -> GT Int
    G3 :: { g3 :: a } -> GT a
    G4 :: forall a b. Show b => b -> GT (a, b)
  type role T representational
  type K :: Type -> Type
  data K a = K
  deriving stock instance Show (GT a)
  deriving via Int instance Num W
  newtype W = W Int deriving (Eq) via Int
  infixl 6 :+:
  foreign import ccall unsafe "math.h sin" csin :: Double -> Double
  foreign import ccall "wrapper" mk :: IO () -> IO (Int)
  foreign import capi "stdio.h putchar" pc :: Int -> IO Int
  default (Int, Double)
  f :: forall a. Num a => a -> a
  f x = g x where { g :: a -> a; g = (+ 1) }
  {-# NOINLINE [1] f #-}
  {-# SPECIALIZE f :: Int -> Int #-}
  {-# SPECIALIZE INLINE [~2] f :: Double -> Double #-}
  {-# RULES "f/f" forall x. f (f x) = f x; "g" [2] forall (y :: Int). f y = y #-}
  {-# ANN f "note" #-}
  {-# ANN module 'c' #-}
  (p, q) = (1, 2)
  pattern Z a b <- (a, b) where { Z a b = (a, b) }
  pattern Y :: forall a. () => Show a => a -> Maybe a
  pattern Y { yy } = Just yy
  pattern a :< b <- (a, b)
  {-# COMPLETE Y #-}
  h = 3 :: Int
  type data TD = TD1 | TD2
 |]
