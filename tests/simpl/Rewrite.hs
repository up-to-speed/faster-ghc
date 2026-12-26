{-# LANGUAGE MagicHash, UnboxedTuples, ScopedTypeVariables, RankNTypes, GADTs, BangPatterns, TypeApplications #-}
{-# OPTIONS_GHC -fenable-rewrite-rules #-}
-- Rules of a program, which GHC uses at -O0 only with -fenable-rewrite-rules.
module Rewrite where

import GHC.Exts

-- Rules for a function of this module, in several phases.
f :: Int -> Int
f x = x
{-# NOINLINE [1] f #-}

g :: Int -> Int -> Int
g x _ = x
{-# NOINLINE g #-}

h :: a -> a
h x = x
{-# NOINLINE h #-}

{-# RULES
"f/g"     forall x y. f (g x y) = g y x
"f/h" [2] forall x. f (h x) = f x
"g/lit"   forall x. g x 3 = x
"g/same"  forall x. g x x = f x
"h/h"     forall x. h (h x) = h x
"h/fun"   forall (k :: Int -> Int -> Int). h (\x y -> k y x) = k
"h/twice" forall (k :: Int -> Int -> Int). h (\x -> k x x) = k 0
"map/map2" forall p q (xs :: [Int]). mapp p (mapp q xs) = mapp (\x -> p (q x)) xs
"mapp/id"  mapp (\x -> x) = id
"build2"  forall k z (b :: forall b. (a -> b -> b) -> b -> b). foldr2 k z (build2 b) = b k z
"seq"     forall x. seq (h x) = oddly (h x)
  #-}

mapp :: (a -> b) -> [a] -> [b]
mapp _ [] = []
mapp k (x : xs) = k x : mapp k xs
{-# NOINLINE mapp #-}

foldr2 :: (a -> b -> b) -> b -> [a] -> b
foldr2 k z = go where { go [] = z; go (y : ys) = k y (go ys) }
{-# NOINLINE [0] foldr2 #-}

build2 :: forall a. (forall b. (a -> b -> b) -> b -> b) -> [a]
build2 k = k (:) []
{-# NOINLINE [1] build2 #-}

newtype Odd = Odd Int
data Pair = Pair Int Int

oddly :: a -> b -> b
oddly !_ e = e
{-# NOINLINE oddly #-}

u1, u2, u3 :: Int -> Int
u1 x = f (g x 4)
u2 x = f (h x)
u3 x = f (h (g x x))

v1 :: Int -> Int -> Int
v1 x y = g x 3 + g y (f y)

v2 :: Int -> Int
v2 = h (h (h f))

v3 :: Int -> Int
v3 y = h (\x -> g x x) `seq` h (\x -> g y x) 2

w1, w2, w3 :: [Int] -> [Int]
w1 xs = mapp f (mapp (g 2) xs)
w2 xs = mapp (\x -> x) xs
w3 xs = mapp (let k = f in \x -> k (g x x)) (mapp (\x -> f x) xs)

s1 :: Int
s1 = foldr2 (+) 0 (build2 (\c n -> c 1 (c 2 n)))

s2 :: Int -> Int
s2 y = foldr2 (\a b -> a + b) y (build2 (\c n -> let t = f y in c t (c 2 n)))

q1 :: Odd -> Int -> Int
q1 x e = x `seq` e

q2 :: Odd -> Int -> Int
q2 (Odd x) e = x `seq` Odd x `seq` e

q3 :: Int -> Int -> Int
q3 x e = h x `seq` e

q4 :: Int -> Int -> Int
q4 x e = case h (Odd x) of !_ -> case h (h e) `seq` x of { 0 -> e; n -> n }

q5 :: Int -> Int -> (# Int, Int #)
q5 x e = h x `seq` (# e, x #)

-- Rules for functions of other modules, which a module keeps in a list of its own.
{-# RULES
"not/not"   forall b. not (not b) = b
"len/map"   forall k (xs :: [a]). length (map k xs) = length xs
"show/int"  forall (x :: Int). show x = shown x
"plus/0"    forall (x :: Int). x + 0 = x
"+#/same"   forall x. x +# x = 2# *# x
"case"      forall x (a :: Int) b. h (case x of { True -> a; False -> b }) = f (if x then b else a)
"un/odd"    forall x. unOdd (Odd x) = f x
"let"       forall x y. pairUp x (Just y) = (y, x)
"lits"      forall x. named "a" x = named "b" x
"lam/case"  forall (k :: Int -> Int). each (\p -> case p of { Pair a b -> k (g a b) }) = k
"tyapp"     forall (r :: forall a. a -> a). ranked r = r True
  #-}

shown :: Int -> String
shown _ = "int"
{-# NOINLINE shown #-}

unOdd :: Odd -> Int
unOdd (Odd x) = x
{-# NOINLINE unOdd #-}

pairUp :: a -> Maybe a -> (a, a)
pairUp x (Just y) = (x, y)
pairUp x Nothing = (x, x)
{-# NOINLINE pairUp #-}

named :: String -> a -> a
named _ x = x
{-# NOINLINE named #-}

each :: (Pair -> Int) -> Int -> Int
each k x = k (Pair x x)
{-# NOINLINE each #-}

ranked :: (forall a. a -> a) -> Bool
ranked r = r False
{-# NOINLINE ranked #-}

poly :: (Show a, Num a) => a -> String
poly x = show (x + 0)
{-# NOINLINE poly #-}
{-# SPECIALISE poly :: Int -> String #-}
{-# SPECIALISE INLINE [1] poly :: Integer -> String #-}

a1 :: Bool -> Bool
a1 b = not (not (not b))

a2 :: [Int] -> Int
a2 xs = length (map (+ 0) (map f xs)) + 0

a3 :: Int -> String
a3 x = show (x + 0) ++ show (g x 3)

a4 :: Int# -> Int# -> Int#
a4 x y = (x +# x) +# (y +# x)

a5 :: Bool -> Int -> Int
a5 b x = h (case b of { True -> x; False -> x + 1 })

a6 :: Int -> Int
a6 x = unOdd (Odd (x + 1)) + f (let t = x + 1 in g t t)

a7 :: Int -> (Int, Int)
a7 x = pairUp x (let y = x * x in Just (y + y))

a8 :: Int -> Int
a8 x = named "a" (named "c" x)

a9 :: Int -> Int
a9 = each (\p -> case p of { Pair a b -> negate (g a b) })

a10 :: Bool
a10 = ranked id && ranked (\x -> x)

a11 :: Int -> Integer -> String
a11 x y = poly x ++ poly y ++ poly (2.5 :: Double)

-- Phases before the last one, where the wrappers of constructors aren't inlined yet.
data Strict = Strict !Int {-# UNPACK #-} !Int | Lazy Int
data Unpacked = Unpacked {-# UNPACK #-} !(Int, Bool) !Odd

b1 :: Int -> Int -> Int
b1 x y = case Strict (x + y) (f y) of { Strict p q -> p + q * p; Lazy z -> z }
b2 :: Int -> Int
b2 x = let s = Strict (f x) (f (f x)) in case s of { Strict p q | p > q -> p; _ -> case s of { Strict p _ -> p + x; _ -> 0 } }
b3 :: (Int, Bool) -> Int
b3 p = case Unpacked p (Odd 3) of Unpacked (n, True) o -> n + unOdd o; Unpacked (_, b) (Odd k) -> if b then 0 else k

-- Rules that match the same call.
over :: Int -> Int -> Int
over a b = a - b
{-# NOINLINE over #-}
{-# RULES
"over/any"  forall x y. over x y = f x + y
"over/0"    forall y. over 0 y = y
"over/00"   over 0 0 = 1
"over/same" forall x. over x x = 2
  #-}
c1, c2, c3, c4 :: Int -> Int
c1 x = over x (x + 1)
c2 x = over 0 x
c3 _ = over 0 0
c4 x = over x x

inA :: Int -> Int
inA x = h x + 1
{-# INLINE [2] inA #-}
inB :: Int -> Int
inB x = inA x + inA (x + 1)
{-# INLINE [~1] inB #-}
inC :: Int -> Int
inC x = inB (inB x)
