{-# LANGUAGE LambdaCase, MultiWayIf, RecordWildCards, NamedFieldPuns, TupleSections, TypeApplications, ScopedTypeVariables, BangPatterns, ParallelListComp, TransformListComp, Arrows, RecursiveDo, ImplicitParams, OverloadedStrings, StandaloneDeriving, DerivingVia, DeriveTraversable, StandaloneKindSignatures, PartialTypeSignatures, OverloadedLabels, UnboxedTuples, MagicHash, NumericUnderscores, MonadComprehensions, EmptyCase, OverloadedRecordDot, KindSignatures, LinearTypes, NegativeLiterals #-}
{-# OPTIONS_GHC -Wno-partial-type-signatures #-}
module Uses where

import Prelude hiding (lookup)
import qualified Data.Map as M
import Data.Map (Map, lookup)
import Control.Arrow (returnA, (>>>), (&&&))
import Control.Monad.Fix (mfix)
import Control.Monad.ST
import Data.Coerce
import Data.IORef
import Data.Kind
import Data.Monoid (Sum (..))
import Data.String (IsString (..))
import GHC.Exts (Int (I#), sortWith, (+#), the, groupWith)
import Shapes hiding (rank, (<+>))
import qualified Shapes as S ((<+>), rank)

type T :: Type -> Type
data T a = Leaf | Node { left :: T a, value :: a, right :: T a }
  deriving (Functor, Foldable, Traversable)
deriving instance Show a => Show (T a)
deriving via (Sum Int) instance Semigroup Count

newtype Count = Count Int deriving newtype (Num, Eq) deriving stock Show
newtype Name = Name String
instance IsString Name where fromString = Name

grow :: forall a. Ord a => a -> T a -> T a
grow new = go
  where
    go :: T a -> T a
    go Leaf = Node Leaf new Leaf
    go t@Node { .. }
      | new < value = t { left = go left }
      | True <- new > value = Node { right = go right, .. }
      | otherwise = t

puns :: Shape -> (Double, Colour)
puns Rect { width, colour } = (width, colour)
puns s = (radius s, s.colour)

choose :: Int -> String
choose n = if | n < 0 -> "less" | n == 0, let z = "zero" -> z | otherwise -> (\case { 1 -> "one"; _ -> "more" }) n

lists :: [Int] -> [(Int, Char)]
lists xs = [(x, c) | x <- xs, odd x | c <- ['a' ..]] ++ [(the x, 'g') | x <- xs, then group by x using groupWith] ++ [(y, 'm') | y <- xs, then sortWith by y, then take 3]

names :: Map String Int -> Maybe Int
names m = do
  a <- lookup "a" m
  let b = a + 1
      f :: Int -> Int
      f !x = x * b
  c <- M.lookup @String "c" m
  pure (f c)

knot :: IO [Int]
knot = mdo
  r <- newIORef (take 3 ones)
  let ones = 1 : ones
  rec { a <- pure (length b); b <- readIORef r }
  pure (a : b)

arrow :: (Int -> Int) -> Int -> (Int, Bool)
arrow f = proc x -> do
  y <- f -< x + 1
  z <- (if y > 2 then returnA -< y else f -< x)
  case z of
    0 -> returnA -< (y, True)
    _ -> do { let { w = z * 2 }; returnA -< (w, False) }

implicit :: (?limit :: Int) => Int -> Bool
implicit n = n < ?limit

limited :: Bool
limited = let ?limit = 10 in implicit 3

partial :: _ -> Int
partial x = coerce (Sum (x :: Int)) + 1_000 + fst (S.rank (length @[])) `seq` 1

boxes :: Int -> (# Int, Int #)
boxes (I# n) = (# I# (n +# 1#), -1 #)

linear :: a %1 -> a
linear x = x

counted :: Count
counted = Count 1 <> 2

op, (|>) :: Shape -> Shape -> Shape
op = (S.<+>)
a |> b = a `op` b
section :: [Int]
section = map (subtract 1) (map (+ 1) (map (2 *) [1, 3 .. 9])) ++ [negate 1, - 2]

state :: Int
state = runST (do { let { x = 1 }; return x })

foreign import ccall unsafe "math.h sin" c_sin :: Double -> Double
foreign export ccall limitedC :: Int -> Int
limitedC :: Int -> Int
limitedC = (+ 1)

typed :: String
typed = show @Int 3 ++ (show :: Bool -> String) True ++ maybe "" id (Just "x") ++ [c | Just c <- [Just 'c', Nothing]]
