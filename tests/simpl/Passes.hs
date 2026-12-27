{-# LANGUAGE BangPatterns, MagicHash, UnboxedTuples, UnboxedSums, GADTs, RankNTypes, TypeFamilies, ScopedTypeVariables #-}
{-# OPTIONS_GHC -O2 #-}
-- | One module that gives every pass of the optimiser something to do. `run.sh` compares each pass with GHC's.
module Passes
  ( total, totals, Shape(..), area, areas, mean, search, lastOf, collatz, lookupIn, spread, histogram, runState', step, counted
  , countdown, exits, hexes, name, table, Tree(..), insert, depth, fromTree, sizes, Expr(..), eval, Some(..), describe
  , Key(..), Bag(..), grouped, writeAll, swapped, choose, wide, narrow, clamp, joined, absent, boxed, partial, rounds
  ) where

import Data.IORef
import Data.List (foldl')
import Data.Word
import GHC.Exts
import Numeric (showHex)

-- Specialise, and rules for the copies

class Monoid' a where
  zero :: a
  plus :: a -> a -> a
  many :: [a] -> a
  many = foldr plus zero

instance Monoid' Int where { zero = 0; plus = (+) }
instance (Monoid' a, Monoid' b) => Monoid' (a, b) where
  zero = (zero, zero)
  plus (a, b) (c, d) = (plus a c, plus b d)

total :: (Monoid' a, Ord a) => a -> [a] -> a
total limit = go zero
  where go acc [] = acc
        go acc (x : xs) | acc > limit = acc
                        | otherwise = go (plus acc x) xs

totals :: [Int] -> [(Int, Int)] -> (Int, (Int, Int), (Int, Int))
totals xs ys = (total 100 xs, total (1, 2) ys, many ys)

-- Worker/wrapper: strict and absent arguments, products as results

data Shape = Circle !Double | Box { width, height :: !Double } | Lines [(Double, Double)] deriving (Eq, Show)

area :: Shape -> Double
area (Circle r) = pi * r * r
area (Box w h) = w * h
area (Lines ps) = go ps 0
  where go ((x, y) : rest@((x', y') : _)) !acc = go rest (acc + x * y' - x' * y)
        go _ acc = abs acc / 2

areas :: [Shape] -> (Double, Int)
areas = foldl' (\(s, n) x -> let !a = area x in (s + a, n + 1)) (0, 0)

mean :: [Shape] -> Maybe Double
mean xs = case areas xs of { (_, 0) -> Nothing; (s, n) -> Just (s / fromIntegral n) }

absent :: Int -> (Int, Int) -> String -> Int
absent n (a, _) why
  | n > 1000 = error ("absent: " ++ why ++ show a)
  | otherwise = case absent (n + a) (a, undefined) why of { 0 -> n; k -> k + 1 }

boxed :: Int -> Int -> (Int, Int)
boxed x y = if x > y then boxed (x - y) y else (if even x then x else y, x * y)
{-# NOINLINE boxed #-}

-- LiberateCase and SpecConstr

search :: Maybe Int -> [Int] -> Int
search m = go 0
  where go !i [] = i
        go i (x : xs) = case m of { Nothing -> go (i + 1) xs; Just k | k == x -> i | otherwise -> go (i + 2) xs }

lastOf :: [a] -> Maybe a
lastOf [] = Nothing
lastOf [x] = Just x
lastOf (_ : xs@(_ : _)) = lastOf xs

collatz :: Int -> (Int, Int)
collatz n0 = go (n0, 0)
  where go (1, k) = (k, 1)
        go (n, k) | even n = go (n `quot` 2, k + 1)
                  | k > 1000 = (k, n)
                  | otherwise = go (3 * n + 1, k + 1)

lookupIn :: Eq k => k -> [(k, v)] -> Either String v
lookupIn k = go where { go [] = Left "none"; go ((k', v) : r) = if k == k' then Right v else go r }

-- FloatOut and CSE

spread :: Int -> [Int] -> [[Int]]
spread n xs = map (\x -> map (\y -> x * y + length table + expensive n) (filter (> expensive n) xs)) xs
  where expensive k = sum [1 .. k * k]

table :: [Int]
table = [i * i | i <- [1 .. 20], odd i]

histogram :: [Word8] -> [(Word8, Int)]
histogram ws = [(w, length (filter (== w) ws)) | w <- [minBound .. maxBound], length (filter (== w) ws) > 0]

joined :: Int -> Int -> Int
joined a b = (a * b + 1) `max` (if a > 3 then a * b + 1 else a * b + 2)

-- CallArity, one-shot functions and state

runState' :: Int -> [Int] -> (Int, [Int])
runState' s0 xs = foldr (\x k s acc -> if x > s then k x (s : acc) else k (s - x) acc) (,) xs s0 []

step :: IORef Int -> Int -> IO Bool
step r n = do
  old <- readIORef r
  let new = old + n
  writeIORef r $! new
  if new > 100 then modifyIORef' r (subtract 100) >> pure True else pure False

counted :: IORef Int -> [Int] -> IO Int
counted r xs = do { bs <- mapM (step r) xs; pure (length (filter id bs)) }

writeAll :: (Int -> IO ()) -> Int -> IO ()
writeAll put n = go 0 where go i | i >= n = pure () | otherwise = put i >> go (i + 1)

-- Exitify

countdown :: Int -> Int -> Int
countdown n k = let go 0 = k * expensive k; go m = go (m - 1) in go n
  where expensive j = product [1 .. j]

exits :: [Int] -> Int -> Either Int String
exits xs lim = go xs 0
  where go [] acc = Right (showHex (abs acc) "")
        go (y : ys) acc | acc > lim = Left (acc * lim + y)
                        | otherwise = go ys (acc + y)

-- Strings, rules and constant folding

hexes :: [Int] -> String
hexes = concatMap (\n -> showHex n "U" ++ ";")

name :: Int -> String
name 0 = "zero"
name n | n < 0 = "minus " ++ name (negate n)
       | otherwise = "some"

clamp :: Int -> Int
clamp x = (x + 3 - 1) * 1 + (if x * 0 == 0 then 4 else 5)

wide :: Word8 -> Int -> Word
wide a b = fromIntegral a + fromIntegral (fromIntegral b :: Word8)

narrow :: Integer -> Int
narrow i = fromInteger (i + 1) + fromInteger 7

swapped :: (Int -> Int) -> [Int] -> [Int]
swapped f = map f . map (+ 1)
{-# NOINLINE [1] swapped #-}
{-# RULES "swapped/id" swapped (\x -> x) = map (+ 1) #-}

rounds :: [Int] -> [Int]
rounds xs = swapped (\x -> x) xs ++ swapped (* 2) xs

choose :: Int -> Char -> Int
choose n c = case c of { 'a' -> n; 'b' -> n + 1; 'c' | n > 3 -> 5; _ -> case c of { 'd' -> 7; 'a' -> 8; _ -> n } }

-- Data types, dictionaries and coercions

data Tree k = Leaf | Node { left :: Tree k, key :: !k, right :: Tree k, size :: {-# UNPACK #-} !Int }

sized :: Tree k -> Int
sized Leaf = 0
sized t = size t

node :: Tree k -> k -> Tree k -> Tree k
node l k r = Node l k r (sized l + sized r + 1)

insert :: Ord k => k -> Tree k -> Tree k
insert k Leaf = node Leaf k Leaf
insert k t@(Node l k' r _) = case compare k k' of { LT -> node (insert k l) k' r; GT -> node l k' (insert k r); EQ -> t }
{-# INLINABLE insert #-}

depth :: Tree k -> Int
depth Leaf = 0
depth (Node l _ r _) = 1 + max (depth l) (depth r)

fromTree :: Tree k -> [k]
fromTree t = go t [] where { go Leaf = id; go (Node l k r _) = go l . (k :) . go r }

sizes :: [Int] -> (Int, Int)
sizes xs = let t = foldr insert Leaf xs in (sized t, depth t)

data Expr a where
  Lit :: Int -> Expr Int
  Add :: Expr Int -> Expr Int -> Expr Int
  IsZero :: Expr Int -> Expr Bool
  If :: Expr Bool -> Expr a -> Expr a -> Expr a

eval :: Expr a -> a
eval (Lit n) = n
eval (Add a b) = eval a + eval b
eval (IsZero e) = eval e == 0
eval (If c a b) = if eval c then eval a else eval b

data Some = forall a. (Show a, Ord a) => Some a [a]

describe :: Some -> String
describe (Some x xs) = if any (> x) xs then show x else show (length xs)

newtype Key = Key { unKey :: Int } deriving (Eq, Ord)

class Bag f where { type Elem f; empty :: f; add :: Elem f -> f -> f; items :: f -> [Elem f] }
instance Bag [a] where { type Elem [a] = a; empty = []; add = (:); items = id }
instance Bag (Tree Key) where { type Elem (Tree Key) = Key; empty = Leaf; add = insert; items = fromTree }

grouped :: [Int] -> [Int]
grouped xs = map unKey (items (foldr (add . Key) (empty :: Tree Key) xs))

partial :: Int -> (# Int | (# #) #) -> (# Int, Bool #)
partial n (# m | #) = (# n + m, True #)
partial n (# | (# #) #) = (# n, False #)
