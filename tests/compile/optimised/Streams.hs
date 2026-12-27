{-# OPTIONS_GHC -O2 #-}
{-# LANGUAGE ExistentialQuantification, BangPatterns, MagicHash, UnboxedTuples, FlexibleContexts, FlexibleInstances, MultiParamTypeClasses, TypeFamilyDependencies, RankNTypes #-}
-- | A library whose functions are meant to disappear: streams with a hidden state, rules between them, and arrays behind a class. `Consumers` uses it.
module Streams
  ( Step(..), Stream(..), Size(..), stream, unstream, smap, sfilter, sfoldl, supto, szip, Array(..), Arrays(..), Mutable, generateA, sumA, mapA, fromListA, traverseA
  , total, largest, Weighted(..), weigh, report
  ) where

import Control.Monad.ST (ST, runST)
import Data.Kind (Type)
import GHC.Exts (SmallArray#, SmallMutableArray#, indexSmallArray#, newSmallArray#, unsafeFreezeSmallArray#, writeSmallArray#, Int(..))
import GHC.ST (ST(..))

data Step s a = Done | Skip s | Yield a s

data Size = Exact !Int | Unknown deriving (Eq, Show)

data Stream a = forall s. Stream (s -> Step s a) s Size

stream :: [a] -> Stream a
stream xs0 = Stream next xs0 Unknown
  where next [] = Done
        next (x : xs) = Yield x xs
{-# INLINE [0] stream #-}

unstream :: Stream a -> [a]
unstream (Stream next s0 _) = go s0
  where go s = case next s of { Done -> []; Skip s' -> go s'; Yield x s' -> x : go s' }
{-# INLINE [0] unstream #-}

{-# RULES "stream/unstream" forall s. stream (unstream s) = s #-}

smap :: (a -> b) -> [a] -> [b]
smap f xs = unstream (mapS f (stream xs))
{-# INLINE smap #-}

mapS :: (a -> b) -> Stream a -> Stream b
mapS f (Stream next s0 n) = Stream (\s -> case next s of { Done -> Done; Skip s' -> Skip s'; Yield x s' -> Yield (f x) s' }) s0 n
{-# INLINE [0] mapS #-}

sfilter :: (a -> Bool) -> [a] -> [a]
sfilter p xs = unstream (filterS p (stream xs))
{-# INLINE sfilter #-}

filterS :: (a -> Bool) -> Stream a -> Stream a
filterS p (Stream next s0 _) = Stream step s0 Unknown
  where step s = case next s of { Done -> Done; Skip s' -> Skip s'; Yield x s' | p x -> Yield x s' | otherwise -> Skip s' }
{-# INLINE [0] filterS #-}

sfoldl :: (b -> a -> b) -> b -> [a] -> b
sfoldl f z xs = case stream xs of Stream next s0 _ -> go z s0 where { go !acc s = case next s of { Done -> acc; Skip s' -> go acc s'; Yield x s' -> go (f acc x) s' } }
{-# INLINE sfoldl #-}

supto :: Int -> Int -> [Int]
supto lo hi = unstream (Stream (\i -> if i > hi then Done else Yield i (i + 1)) lo (Exact (max 0 (hi - lo + 1))))
{-# INLINE supto #-}

szip :: [a] -> [b] -> [(a, b)]
szip xs ys = unstream (zipS (stream xs) (stream ys))
{-# INLINE szip #-}

zipS :: Stream a -> Stream b -> Stream (a, b)
zipS (Stream nextA sa0 na) (Stream nextB sb0 nb) = Stream next (sa0, sb0, Nothing) (smaller na nb)
  where
    next (sa, sb, Nothing) = case nextA sa of { Done -> Done; Skip sa' -> Skip (sa', sb, Nothing); Yield a sa' -> Skip (sa', sb, Just a) }
    next (sa, sb, Just a) = case nextB sb of { Done -> Done; Skip sb' -> Skip (sa, sb', Just a); Yield b sb' -> Yield (a, b) (sa, sb', Nothing) }
{-# INLINE [0] zipS #-}

smaller :: Size -> Size -> Size
smaller (Exact a) (Exact b) = Exact (min a b)
smaller _ _ = Unknown

-- Arrays: a class with a superclass-like context in its methods, and a type family for the version that can be written to.

type family Mutable (v :: Type -> Type) = (m :: Type -> Type -> Type) | m -> v
type instance Mutable Array = Writing

data Array a = Array {-# UNPACK #-} !Int {-# UNPACK #-} !Int (SmallArray# a)
data Writing s a = Writing {-# UNPACK #-} !Int (SmallMutableArray# s a)

class Arrays v a where
  new :: Int -> ST s (Mutable v s a)
  write :: Mutable v s a -> Int -> a -> ST s ()
  freeze :: Mutable v s a -> ST s (v a)
  size :: v a -> Int
  at :: v a -> Int -> a

instance Arrays Array a where
  new n@(I# n') = ST (\s -> case newSmallArray# n' (error "Streams.new: nothing written here") s of (# s', a #) -> (# s', Writing n a #))
  {-# INLINE new #-}
  write (Writing _ a) (I# i) x = ST (\s -> case writeSmallArray# a i x s of s' -> (# s', () #))
  {-# INLINE write #-}
  freeze (Writing n a) = ST (\s -> case unsafeFreezeSmallArray# a s of (# s', b #) -> (# s', Array 0 n b #))
  {-# INLINE freeze #-}
  size (Array _ n _) = n
  {-# INLINE size #-}
  at (Array o _ a) i = case o + i of I# k -> case indexSmallArray# a k of (# x #) -> x
  {-# INLINE at #-}

generateA :: Arrays v a => Int -> (Int -> a) -> v a
generateA n f = runST (do { m <- new n; let { go i | i >= n = pure () | otherwise = write m i (f i) >> go (i + 1) }; go 0; freeze m })
{-# INLINE generateA #-}

fromListA :: Arrays v a => [a] -> v a
fromListA xs = runST (do { m <- new (length xs); let { go _ [] = pure (); go i (y : ys) = write m i y >> go (i + 1) ys }; go (0 :: Int) xs; freeze m })
{-# INLINABLE fromListA #-}

sumA :: (Arrays v a, Num a) => v a -> a
sumA v = go 0 0 where { n = size v; go !i !acc | i >= n = acc | otherwise = go (i + 1) (acc + at v i) }
{-# INLINABLE sumA #-}

mapA :: (Arrays v a, Arrays v b) => (a -> b) -> v a -> v b
mapA f v = generateA (size v) (f . at v)
{-# INLINE mapA #-}

traverseA :: (Arrays v a, Arrays v b, Applicative f) => (a -> f b) -> v a -> f (v b)
traverseA f v = fromListA <$> traverse f [at v i | i <- [0 .. size v - 1]]
{-# INLINE traverseA #-}

-- Overloaded functions of the usual kind

class Eq a => Weighted a where
  weight :: a -> Int
  weight _ = 1
  heavier :: a -> a -> Bool
  heavier x y = x /= y && weight x > weight y
  parts :: a -> [a]
  parts x = [x]

instance Weighted Int where weight = abs
instance Weighted Bool where { weight b = if b then 2 else 1; heavier = (>) }
instance Weighted a => Weighted [a] where { weight = total; parts = map pure }
instance (Weighted a, Weighted b) => Weighted (Either a b) where { weight = either weight ((+ 1) . weight); parts = either (map Left . parts) (map Right . parts) }

total :: Weighted a => [a] -> Int
total = go 0 where { go !n [] = n; go n (x : xs) = go (n + weight x) xs }
{-# INLINABLE total #-}

largest :: (Weighted a, Show a) => [a] -> Either String a
largest [] = Left "largest: nothing"
largest (x0 : xs0) = go x0 xs0
  where go best [] | weight best < 0 = Left (show best) | otherwise = Right best
        go best (x : xs) = go (if heavier x best then x else best) xs
{-# INLINABLE largest #-}

weigh :: (Weighted a, Functor f) => f a -> f (a, Int)
weigh = fmap (\x -> (x, weight x + length (parts x)))
{-# INLINABLE weigh #-}

-- | Too big to be copied to where it is called, and without a pragma: only @-fspecialise-aggressively@ makes copies for other modules.
report :: (Weighted a, Show a) => String -> [a] -> String
report title xs = concat [title, ": ", summary, if null xs then "" else " in " ++ show (length xs), concatMap line (zip [1 :: Int ..] xs), either ("; none: " ++) (\x -> "; heaviest: " ++ show x) (largest xs)]
  where
    summary | weightOfAll > 100 = "heavy (" ++ show weightOfAll ++ ")" | weightOfAll == 0 = "nothing" | otherwise = show weightOfAll
    weightOfAll = total xs
    line (i, x) | weight x > 10 = "\n" ++ show i ++ ". " ++ show x ++ " weighs " ++ show (weight x) ++ concat [" with " ++ show p | p <- parts x, p /= x]
                | otherwise = "\n" ++ show i ++ ". " ++ show x
