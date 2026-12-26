{-# LANGUAGE Arrows, DataKinds, ImplicitParams, ImpredicativeTypes, LambdaCase, LinearTypes, MagicHash, MultiWayIf, OverloadedLabels, ParallelListComp #-}
{-# LANGUAGE PartialTypeSignatures, RecordWildCards, RecursiveDo, StaticPointers, TemplateHaskellQuotes, TransformListComp, TypeAbstractions, TypeFamilies, UnboxedSums #-}
{-# LANGUAGE UnboxedTuples, UnicodeSyntax, ViewPatterns #-}
{-# OPTIONS_GHC -Wno-partial-type-signatures #-}
-- The text of a pattern that may fail is part of the program. Here are patterns with all kinds of types and expressions in them.
module Texts where

import Control.Arrow (first, returnA, (>>>))
import Control.Monad.Fix (mfix)
import Data.Kind (Constraint, Type)
import Data.List (sortBy)
import Data.Proxy (Proxy (..))
import GHC.Exts (Int#, groupWith, sortWith, the)
import GHC.OverloadedLabels (IsLabel (..))
import GHC.TypeLits (Nat, Symbol)

data a :+: b = a :+: b | L a | R b
data Rec = Rec { field :: Int, (<+>) :: Int -> Int, other :: Maybe Int }
data Some = forall a. Show a => Some a Int
newtype Poly = Poly (forall a. a -> a)
type Tagged :: forall k. k -> Type
data Tagged a = Tagged
newtype Text = Text String
instance IsLabel "here" Text where fromLabel = Text "here"
type family Fam a where Fam Int = Bool

-- Types

plain, brackets :: Maybe Int -> Int
plain x = y where Just (y :: Int) = x
brackets x = y where (Just ((y) :: (Int))) = x

function :: Maybe (Maybe [Int] -> (Int, Bool) -> ()) -> ()
function x = y Nothing (1, True) where Just (y :: Maybe [Int] -> (Int, Bool) -> ()) = x

variables :: forall a b. Maybe (Either a (Maybe b)) -> Either a (Maybe b)
variables x = y where Just (y :: Either a (Maybe b)) = x

operators :: Maybe (Int :+: Bool, Int `Either` Bool) -> (Int :+: Bool)
operators x = y where Just (y :: Int :+: Bool, _ :: Int `Either` Bool) = x

prefix :: Maybe ((:+:) Int Bool, (,) Int Bool, [] Int, (->) Int Bool) -> Int
prefix x = length z where Just (_ :: (:+:) Int Bool, _ :: (,) Int Bool, z :: [] Int, _ :: (->) Int Bool) = x

promoted :: Maybe (Proxy '[Int, Bool], Proxy '( 'True, "text"), Proxy ('[] :: [Type]), Proxy '[ 'True ], Proxy 'c', Proxy 42, Proxy (Int : '[]), Proxy '["a", "b"]) -> Proxy '[Int, Bool]
promoted x = y
  where
    Just (y :: Proxy '[Int, Bool], _ :: Proxy '( 'True, "text"), _ :: Proxy ('[] :: [Type]), _ :: Proxy '[ 'True ], _ :: Proxy 'c', _ :: Proxy 42, _ :: Proxy (Int : '[]), _ :: Proxy '["a", "b"]) = x

quantified :: Maybe (forall a. a -> a, forall a (b :: Type). (Show a, Eq b) => a -> b -> Bool, forall a. Show a => a -> String) -> String
quantified x = z 'x' ++ show (y 'x' 'y') ++ show (w 'x')
  where Just (w :: forall a. a -> a, y :: forall a (b :: Type). (Show a, Eq b) => a -> b -> Bool, z :: forall a. Show a => a -> String) = x

linear :: forall m. Maybe (Int %1 -> Int, Int %m -> Int, Int ⊸ Int, Int → Bool) -> Int
linear x = y 1 where Just (y :: Int %1 -> Int, _ :: Int %m -> Int, _ :: Int ⊸ Int, _ :: Int → Bool) = x

wildcards :: Maybe (Int, Bool -> Char) -> Int
wildcards x = y where Just (y :: _, _ :: _ -> Char) = x

kinds :: Maybe (Proxy (Maybe :: Type -> Type), Proxy (Int :: Type), Tagged @Type Int) -> Proxy Int
kinds x = y where Just (_ :: Proxy (Maybe :: Type -> Type), y :: Proxy (Int :: Type), _ :: Tagged @Type Int) = x

unboxed :: Maybe (Int -> (# Int, Bool #), Int -> (# Int | Bool | () #), () -> Int#) -> Int
unboxed x = case y 1 of (# a, _ #) -> a
  where Just (y :: Int -> (# Int, Bool #), _ :: Int -> (# Int | Bool | () #), _ :: () -> Int#) = x

families :: Maybe (Fam Int) -> Bool
families x = y where Just (y :: Fam Int) = x

long :: Maybe (Either (Maybe [Maybe Int]) (Maybe [Maybe Bool]) -> Either (Maybe [Maybe Bool]) (Maybe [Maybe Int]) -> (Int, Bool, Char, Maybe [Maybe Integer])) -> Int
long x = case y (Left Nothing) (Left Nothing) of (a, _, _, _) -> a
  where Just (y :: Either (Maybe [Maybe Int]) (Maybe [Maybe Bool]) -> Either (Maybe [Maybe Bool]) (Maybe [Maybe Int]) -> (Int, Bool, Char, Maybe [Maybe Integer])) = x

abstractions :: Maybe (Maybe Int) -> Int
abstractions x = y where Just (Just @Int y) = x

-- Expressions

names, sections, lambdas, conditions, lets, blocks, tuples, records, literals, applications, comprehensions :: Maybe Int -> Int
names x = y where Just (id -> y) = x
sections x = a + b + c + d
  where
    Just (subtract 1 . negate -> a) = x
    Just ((`div` 2) -> b) = x
    Just ((2 `div`) -> c) = x
    Just ((+ 1) -> d) = x
lambdas x = a + b + c + d
  where
    Just ((\z -> z + 1) -> a) = x
    Just ((\ ~(z :: Int) !w@_ -> z + w) 1 -> b) = x
    Just ((\case { 0 -> 1; n | even n, n > 2 -> n | otherwise -> 2 }) -> c) = x
    Just ((\cases { 0 (Just m) -> m; n _ -> n }) 1 . Just -> d) = x
conditions x = a + b + c
  where
    Just ((\z -> if z > 1 then z else negate z) -> a) = x
    Just ((\z -> if | z > 1, let { q = z } -> q | True -> 2) -> b) = x
    Just ((\z -> case z of { 1 -> 2; _ -> 3 }) -> c) = x
lets x = a + b + c
  where
    Just ((\z -> let { p = z; q :: Int; q = p + 1; f, g :: Int -> Int; f v = v; g 0 = 1; g v = f v } in g q) -> a) = x
    Just ((\z -> let { (p, q) = (z, z); infixl 6 %%; u %% v = u + v } in let { r | p > q = p | otherwise = q } in r %% p) -> b) = x
    Just ((\z -> case z of { v | v > 1 -> w v | otherwise -> u where { w = id; u = 2 } }) -> c) = x
blocks x = length a + length b + length c + d
  where
    Just ((\z -> do { p <- [z]; let { q = p }; [q]; return q }) -> a) = x
    Just ((\z -> mdo { p <- [z]; q <- [p]; pure q }) -> b) = x
    Just ((\z -> do { rec { p <- [z]; q <- [p] }; pure q }) -> c) = x
    Just (proc z -> do { w <- first id -< (z, z); returnA -< fst w } -> d) = x
tuples x = a + b + c + d
  where
    Just ((,) 1 -> (_, a)) = x
    Just ((,1,) 'c' -> (_, b :: Int, _)) = fmap Just x
    Just ((\z -> (z, 'c')) -> (c, _)) = x
    Just ((\z -> (# z | #)) -> (# d | #)) = x
records x = a + b + c
  where
    Just ((\z -> Rec { field = z, (<+>) = id, other = Nothing }) -> Rec { field = a }) = x
    Just ((\z -> (undefined :: Rec) { field = z, other = Just 1 }) -> Rec { field = b, other = Just _ }) = x
    Just ((\field -> Rec { field, .. }) -> Rec { field = c, .. }) = fmap (const 1) x
      where { (<+>) = id; other = Nothing } 
literals x = a + b + c
  where
    Just ((\z -> (z, 'c', '\n', "text\t", 1.50, 0x1F, 1_000, -1)) -> (a, _, _, _, _ :: Double, _ :: Int, _ :: Int, _ :: Int)) = x
    Just ((\z -> case (# 'c'#, "raw"#, 1#, 2##, 1.5##, 2.5# #) of (# 'c'#, _, 1#, 2##, _, _ #) -> z) -> c) = x
    Just ((\z -> (compare (-1) z, z + 1)) -> (LT, b)) = x
applications x = a + b + c + d
  where
    Just (maybe @Int 1 id . Just -> a) = x
    Just (either (const 0) id . (Right :: Int -> Either Bool Int) -> b) = x
    Just (foldr (\p q -> p + q) 0 . map negate . filter (> 1) . concatMap (replicate 3) . takeWhile (/= 0) . iterate (subtract 1) -> c) = x
    Just ((\z -> [z, 1 .. 9] ++ [z ..] ++ [z .. 9] ++ [1, 2 ..] ++ [] ++ [z] ++ [z, z]) -> d : _) = x
comprehensions x = length a + length b + length c + length d
  where
    Just ((\z -> [p | p <- [z], even p, let { q = p }, q > 1]) -> a) = x
    Just ((\z -> [(p, q) | p <- [z] | q <- [z]]) -> b) = x
    Just ((\z -> [p | p <- [z], then reverse, then sortWith by p, then take 1]) -> c) = x
    Just ((\z -> [(the p, length q) | (p, q) <- [(z, z)], then group by p using groupWith]) -> d) = x

implicit :: (?here :: Int) => Maybe Int -> Int
implicit x = y where Just ((+ ?here) -> y) = x

labels :: Maybe (Text -> Int) -> Int
labels x = y where Just (($ #here) -> y) = x

existential :: Maybe Some -> Int
existential x = y where Just ((\(Some _ n) -> n) -> y) = x

nested :: Maybe (Maybe Int) -> Int
nested x = y where Just (fmap (\z -> (\(id -> v) -> v) z) -> Just y) = x
