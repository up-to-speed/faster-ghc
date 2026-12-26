{-# LANGUAGE GADTs, KindSignatures, TypeFamilies, DerivingStrategies, DeriveAnyClass, DerivingVia, GeneralizedNewtypeDeriving, ExistentialQuantification #-}
module Constructors where

import Data.Kind (Type)
import Data.Monoid (Sum (..))

-- | Prefix
data P a
  -- | with a comment before it
  = P Int -- ^ the first
      !a -- ^ the second
  | Q -- ^ the constructor
      Int
      {-# UNPACK #-} !Double -- ^ the last
  | R Int Int -- ^ the constructor, as none of its parts has one
  | -- | an infix one
    Int :+ a
  | Int -- ^ left
    :- a -- ^ right
  deriving (Show -- ^ how to show it
           )

-- | Some value
data Some
  = -- | any
    forall b. Show b => E b -- ^ which can be shown
  | forall b. (Show b, Eq b) => -- ^ two
    b :=: b
  deriving anyclass Empty

-- | Records
data Rec = Rec
  { -- | the first
    r1 :: Int
  , r2, r3 :: Int -- ^ the second and the third
  , r4 :: {- | inside -} Int
  } -- ^ the last?
  | Rec0 {} -- ^ none
  deriving stock (Eq, {-| ordered -} Ord)
  deriving anyclass Empty -- ^ nothing in it

class Empty a

-- | With 'GADTs'
data G a where
  -- | An integer
  GInt :: Int -- ^ which
       -> G Int -- ^ its result
  -- | Two names
  GA, GB :: G Bool
  GRec :: { g1 :: Int -- ^ a field
          , g2 :: Bool } -> G () -- ^ the result
  GCon :: forall a b. (Show a, Eq b) => a -- ^ shown
       -> b -> G (a, b)
  -- ^ after it
  deriving Eq via Alike a

-- | With the kind of its arguments only
data H :: Type -> Type where
  HInt :: Int -> H Int -- ^ the only one

newtype Alike a = Alike (G a)
instance Eq (Alike a) where _ == _ = True

newtype N = N { unN :: Int -- ^ inside
              } deriving newtype (Num -- ^ numbers
                                 , Eq)
            deriving (Semigroup) via (Sum Int) -- ^ sums

-- | Nothing in it
data Void

-- | A family of data
data family F a -- ^ of all kinds

-- | For integers
data instance F Int = FInt Int -- ^ of integers
  | FNone { f1 :: Int -- ^ a number
          } deriving (Show -- ^ shown
                     )

-- | For booleans
newtype instance F Bool = FBool { unF :: Bool {- ^ which -} } deriving Eq
