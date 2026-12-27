{-# LANGUAGE GADTs, TypeFamilies, DataKinds, PatternSynonyms, ViewPatterns, DefaultSignatures, FunctionalDependencies, RankNTypes, DerivingStrategies #-}
-- | Declarations of all kinds
module Shapes
  ( Shape (.., Square), Colour (..), Named (name, longName), Expr (..), module Shapes
  ) where

import Data.Kind (Type)
import qualified Data.List as L
import Data.Maybe (fromMaybe, mapMaybe)

data Shape
  = Circle { radius :: Double, colour :: !Colour }
  | Rect { width, height :: Double, colour :: !Colour }
  | Many [Shape]
  deriving (Eq, Show)

-- | A colour
data Colour = Red | Green | Blue
  deriving stock (Eq, Ord, Show, Enum, Bounded)

newtype Wrapped f a = Wrapped { unwrap :: f a }

type Pair a = (a, a)

pattern Square :: Double -> Colour -> Shape
pattern Square side c <- Rect side ((== side) -> True) c
  where Square side c = Rect side side c

pattern Pt :: a -> b -> (a, b)
pattern Pt { px, py } = (px, py)

{-# COMPLETE Pt #-}

area :: Shape -> Double
area (Circle r _) = pi * r * r
area Rect { width = w, height } | w < 0 = 0
                                | otherwise = w * height where height = heightOf w
area (Many shapes) = sum (map area shapes)

heightOf :: Double -> Double
heightOf w = let double x = x * two
                 two = 2
             in double w

class Named a where
  name :: a -> String
  name = const "?"
  longName, shortName :: a -> String
  longName x = name x ++ "!" ++ shortName x
  shortName = take 1 . name
  describe :: a -> String
  default describe :: Show a => a -> String
  describe = show
  {-# MINIMAL name | longName #-}

instance Named Shape where
  name shape = case shape of
    Circle {} -> "circle"
    Square _ _ -> "square"
    Rect { colour = Red } -> "red"
    _ | area shape > 1, let big = True, big -> "big"
      | otherwise -> "other"
  shortName = L.reverse . name

instance (Named a, Named b) => Named (a, b) where
  name (x, y) = name x <> name y
  describe _ = "pair"

class Container f where
  type Elem f :: Type
  data Key f
  type Elem f = Int
  empty :: f
  insert :: Elem f -> f -> f
  toL :: f -> [Elem f]

instance Container [a] where
  type Elem [a] = a
  newtype Key [a] = ListKey Int
  empty = []
  insert = (:)
  toL = id

type family Size (c :: Colour) :: Type where
  Size 'Red = Int
  Size _ = Bool

class Convert a b | a -> b where convert :: a -> b
instance Convert Int String where convert = show

data Expr :: Type -> Type where
  Lit :: Int -> Expr Int
  IsZero :: Expr Int -> Expr Bool
  If :: { cond :: Expr Bool, yes, no :: Expr a } -> Expr a
  Pack :: forall a. Show a => a -> Expr ()

eval :: Expr a -> a
eval (Lit n) = n
eval (IsZero e) = eval e == 0
eval (If c t e) = if eval c then eval t else eval e
eval (Pack x) = const () (show x)

infixr 5 <+>
(<+>) :: Shape -> Shape -> Shape
Many a <+> Many b = Many (a ++ b)
a <+> b = Many [a, b]

rank :: (forall a. [a] -> Int) -> Pair Int
rank f = (f "ab", f [True])

firsts :: [Maybe a] -> [a]
firsts = mapMaybe (fromMaybe Nothing . Just)
{-# INLINE firsts #-}
{-# SPECIALISE shown :: Int -> String #-}
{-# NOINLINE [1] shown #-}
shown :: Show a => a -> String
shown = show
{-# RULES "shown/id" forall x. shown (id x) = shown x #-}
{-# DEPRECATED heightOf "use area" #-}
