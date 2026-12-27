{-# LANGUAGE AllowAmbiguousTypes, DataKinds, FlexibleContexts, FlexibleInstances, GADTs, MultiParamTypeClasses, PolyKinds, RankNTypes, ScopedTypeVariables #-}
{-# LANGUAGE TypeApplications, TypeFamilies, TypeOperators, UndecidableInstances, UndecidableSuperClasses #-}
{-# OPTIONS_GHC -freduction-depth=40 #-}
-- | Closed families that take many steps, and what can come on the way: equations that overlap, other families, synonyms, literals, givens and proofs that lead back.
module Steps where

import Data.Coerce (coerce)
import Data.Kind (Constraint, Type)
import Data.Proxy
import Data.Type.Equality
import GHC.TypeLits

type family Position (f :: k) (fs :: [k]) :: Nat where
  Position f (f ': fs) = 0
  Position f (g ': fs) = 1 + Position f fs

class KnownNat (Position f fs) => Mem (f :: k) (fs :: [k])
instance KnownNat (Position f fs) => Mem f fs

position :: forall f fs. Mem f fs => Integer
position = natVal (Proxy @(Position f fs))

data A
data B a
data C (f :: Type -> Type)
data D = D1 | D2

type Short = B D
type Pair a = '[B a, C (Either a)]
type Letters = '[A, B Int, B Bool, C Maybe, C (Either Int), B (B A), Short, Int, Int -> Int, (Int, Bool), Char, Proxy Type, Proxy A, Proxy Nat, [Int]]

type family Append (xs :: [k]) (ys :: [k]) :: [k] where
  Append '[] ys = ys
  Append (x ': xs) ys = x ': Append xs ys

ints :: [Integer]
ints =
  [ position @A @Letters, position @(B Bool) @Letters, position @(C (Either Int)) @Letters, position @(B D) @Letters, position @Short @Letters, position @Int @Letters
  , position @(Int -> Int) @Letters, position @(Int, Bool) @Letters, position @(Proxy Type) @Letters, position @(Proxy Natural') @Letters, position @[Int] @Letters
  , position @"c" @'["a", "b", "c", "d"], position @7 @'[1, 3, 5, 7, 18446744073709551616], position @18446744073709551616 @'[1, 3, 5, 7, 18446744073709551616], position @'x' @'[ 'w', 'x' ]
  , position @'D2 @'[ 'D1, 'D2 ], position @Maybe @'[[], Either Int, Maybe], position @(C (Either Bool)) @(Append Letters (Pair Bool)), position @(B Char) @(Append (Pair Char) Letters)
  , position @(C (Either Bool)) @(Append Letters (Append (Pair Int) (Pair Bool)))
  ]

type Natural' = Nat

-- | Equations that agree where both apply, and one that GHC can use only when it knows that the first doesn't.
type family Or (a :: Bool) (b :: Bool) :: Bool where
  Or 'True b = 'True
  Or a 'True = 'True
  Or 'False 'False = 'False

type family Same (a :: k) (b :: k) :: Bool where
  Same a a = 'True
  Same a b = 'False

type family Has (f :: k) (fs :: [k]) :: Bool where
  Has f '[] = 'False
  Has f (g ': fs) = Or (Same f g) (Has f fs)

has :: (Has (B Bool) Letters ~ 'True, Has (B Char) Letters ~ 'False) => Proxy (Or (Has A Letters) 'False) -> Proxy 'True
has = id

-- | Results that are types, and more families in them.
type family Lookup (k :: Symbol) (table :: [(Symbol, v)]) :: v where
  Lookup k ('(k, v) ': rest) = v
  Lookup k (other ': rest) = Lookup k rest

type Table = '[ '("int", Int), '("list", [Int]), '("function", Int -> Bool), '("family", Lookup "int" '[ '("bool", Bool), '("int", Integer)]), '("maybe", Maybe (Lookup "int" Table'))]
type Table' = '[ '("int", Char)]

int :: Lookup "int" Table -> Lookup "list" Table -> Lookup "function" Table
int n l m = n + sum l > m

family :: Lookup "family" Table -> Lookup "maybe" Table -> String
family n c = maybe id (:) c (show (n + 1))

-- | Sums with a zero, which GHC leaves out before it works out the other side, and families in arguments.
type family Depth (fs :: [k]) :: Nat where
  Depth '[] = 0
  Depth '[f] = 0 + 5
  Depth (f ': g ': fs) = Depth (g ': fs) + 0

type family Twice (n :: Nat) :: Nat where
  Twice 0 = 1
  Twice n = Twice (Half n) + Twice (Half n)

type family Half (n :: Nat) :: Nat where
  Half 0 = 0
  Half 1 = 0
  Half n = 1 + Half (n - 2)

sums :: [Integer]
sums = [natVal (Proxy @(Depth Letters)), natVal (Proxy @(Twice 9)), natVal (Proxy @(Half 21 + Position Char Letters)), natVal (Proxy @(Position Char Letters + 2))]

-- | Proofs that lead there and back.
there :: Proxy (Position Char Letters) -> Proxy 10
there x = x

back :: Proxy 10 -> Proxy (Position Char Letters)
back x = x

around :: Proxy (Position Char Letters) -> Proxy (Position (B (B A)) Letters) -> (Proxy (Position Char Letters), Proxy 5)
around x y = (back (there x), (coerce y :: Proxy 5))

newtype At (n :: Nat) a = At a

cast :: At (Position Char Letters) Int -> At 10 Int
cast (At x) = coerce (At (x + 1) :: At (Position Char Letters) Int)

equal :: Position Char Letters :~: 10
equal = Refl

given :: forall f fs. (Position f fs ~ 3, Mem f fs) => Proxy f -> Proxy (1 + Position f fs) -> (Integer, Proxy 4)
given _ p = (position @f @fs, p)

choose :: forall n. n :~: Position Char Letters -> Proxy n -> Proxy 10
choose Refl p = p

data Some where
  Some :: Mem f Letters => Proxy f -> Some

somes :: [Some]
somes = [Some (Proxy @A), Some (Proxy @(B Int)), Some (Proxy @Char), Some (Proxy @[Int])]

type family All (c :: k -> Constraint) (xs :: [k]) :: Constraint where
  All c '[] = ()
  All c (x ': xs) = (c x, All c xs)

shown :: All Show '[a, b, Int] => a -> b -> String
shown a b = show a ++ show b

useShown :: String
useShown = shown 'x' True
