{-# LANGUAGE KindSignatures, MagicHash, RankNTypes, ScopedTypeVariables, UnboxedTuples #-}
-- | Rules that GHC can't use as they are, or that belong to another module
module Rules where

import Data.Char (toUpper)
import Data.List (sortBy)
import Data.Maybe (fromMaybe, mapMaybe)
import GHC.Exts (Int (..), Int#, (+#))

-- Rules for functions of other modules
{-# RULES "map/toUpper" map toUpper = shout #-}
{-# RULES "fromMaybe/id" [2] forall x . fromMaybe x (Just x) = id x #-}
{-# RULES "sortBy/flip" [~1] forall (f :: a -> a -> Ordering) xs . sortBy (\ x y -> f y x) xs = reverse (sortBy f xs) #-}
{-# RULES "mapMaybe/numbers" [~] forall xs . mapMaybe (\ x -> if x > (3 :: Int) then Just (x, 'c') else Nothing) xs = zip xs "text" #-}
{-# RULES "map/cases" forall (g :: forall b . b -> b) ys . map (\ y -> case y of { (a, _) -> g a; }) ys = g (map fst ys :: [Maybe Int]) #-}

shout :: String -> String
shout = map toUpper
{-# NOINLINE shout #-}

-- What is left of the left side has no function at its head.
{-# RULES "eta" forall (f :: Int -> Int) . apply (\ x -> f x) = f #-}
{-# RULES "dictionary" forall (x :: a) y . apply2 (x :: Eq a => a) y = y #-}

apply :: (Int -> Int) -> Int -> Int
apply f = f
{-# NOINLINE apply #-}

apply2 :: a -> b -> b
apply2 _ y = y
{-# NOINLINE apply2 #-}

{-# RULES "suspicious" forall (x :: a) y . less (x :: Ord a => a) y = lessThan x y #-}
less :: a -> a -> Bool
less _ _ = True
{-# NOINLINE less #-}

lessThan :: Ord a => a -> a -> Bool
lessThan = (<)

use :: Int -> Bool -> Int
use n b = if b then n else 0
{-# NOINLINE use #-}

{-# SPECIALISE equal :: Num b => Int -> Int -> b -> b #-}
{-# SPECIALISE equal :: Show b => [Int] -> [Int] -> b -> b #-}
equal :: Eq a => a -> a -> b -> b
equal x y z = if x == y then z else z

{-# RULES "unboxed" forall x . unboxed x = 7# #-}
unboxed :: Int# -> Int#
unboxed x = case x of { 3# -> 4#; _ -> x +# 1# }
{-# NOINLINE unboxed #-}

{-# RULES "tuple" forall (x :: a) (y :: b) . both (x, y) = both (undefined :: (a, b)) #-}
both :: (a, b) -> Int
both _ = 1
{-# NOINLINE both #-}
