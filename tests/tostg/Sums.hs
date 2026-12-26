{-# LANGUAGE MagicHash, UnboxedSums, UnboxedTuples, DataKinds, KindSignatures, PolyKinds, RankNTypes #-}

-- | Unboxed sums whose fields don't fit the places that hold them, so that values have to be cast: made, passed on and taken apart, in
-- scrutinees, alternatives, bodies and right-hand sides of lets, and recursive groups.
module Sums where

import GHC.Exts
import GHC.Int
import GHC.Word

type S = (# Int# | Word# | Char | Double# | Float# #)
type T = (# Int8# | Word16# | Addr# | (# Int32#, Word64# #) | (# #) #)
type U = (# Int64# | Addr# | Word8# #)

a1 :: Int# -> Word# -> Int -> S
a1 i w n = case n of
  0 -> (# i | | | | #)
  1 -> (# | w | | | #)
  2 -> (# | | 'x' | | #)
  3 -> (# | | | int2Double# i | #)
  _ -> (# | | | | int2Float# i #)

b1 :: S -> Int
b1 s = case s of
  (# i | | | | #) -> I# i
  (# | w | | | #) -> I# (word2Int# w)
  (# | | c | | #) -> fromEnum c
  (# | | | d | #) -> I# (double2Int# d)
  (# | | | | f #) -> I# (float2Int# f)

a2 :: Int8# -> Word16# -> Addr# -> Int32# -> Word64# -> Int -> T
a2 a b c d e n = case n of
  0 -> (# a | | | | #)
  1 -> (# | b | | | #)
  2 -> (# | | c | | #)
  3 -> (# | | | (# d, e #) | #)
  _ -> (# | | | | (# #) #)

b2 :: T -> Int
b2 s = case s of
  (# i | | | | #) -> I# (int8ToInt# i)
  (# | w | | | #) -> I# (word2Int# (word16ToWord# w))
  (# | | c | | #) -> case indexCharOffAddr# c 0# of 'a'# -> 1; _ -> 2
  (# | | | (# x, y #) | #) -> I# (int32ToInt# x +# word2Int# (word64ToWord# y))
  (# | | | | (# #) #) -> 0

-- Nested: casts in scrutinees, in bodies of lets and in their right-hand sides.
nest :: Int -> Int -> Int
nest x y =
  let f z = case a1 z 3## x of
        (# i | | | | #) -> b1 (# i +# 1# | | | | #) + g y
        _ -> b1 (# 7# | | | | #)
      g q = let h r = b1 (# r | | | | #) + b2 (# intToInt8# r | | | | #)
                k = b1 (# 3# | | | | #)
            in case q of
                 I# 5# -> k + h 6#
                 I# n -> h n + b2 (# | | "abc"# | | #)
  in case x of
       I# n -> f n + b1 (# n *# 2# | | | | #) + (case y of I# m -> b1 (# m | | | | #))

u1 :: Int64# -> Addr# -> Word8# -> Int -> U
u1 a b c n = case n of 0 -> (# a | | #); 1 -> (# | b | #); _ -> (# | | c #)

u2 :: U -> (# Int, Int #)
u2 u = case u of
  (# a | | #) -> (# I# (int64ToInt# a), 0 #)
  (# | b | #) -> (# I# (addr2Int# b), 1 #)
  (# | | c #) -> (# W8# c `seq` 3, 2 #)

-- A sum taken apart where it is made.
here :: Int -> Int
here (I# n) =
  case (# n | | | | #) :: S of
    (# i | | | | #) -> I# (i +# 1#)
    (# | w | | | #) -> I# (word2Int# w)
    _ -> 0

one :: Int -> Int
one (I# n) = case (# | n #) :: (# Char | Int# #) of
  (# | m #) -> I# m
  (# c | #) -> fromEnum c

single :: (# Int# | Word# #) -> Int
single s = case s of t -> two t t

two :: (# Int# | Word# #) -> (# Int# | Word# #) -> Int
two a b = case a of
  (# i | #) -> case b of (# j | #) -> I# (i +# j); (# | w #) -> I# (word2Int# w +# i)
  (# | v #) -> case b of (# j | #) -> I# (j -# word2Int# v); (# | w #) -> W# (plusWord# v w) `seq` 1

mutual :: Int -> Int
mutual (I# n) =
  let ev, od :: Int# -> (# Int# | Word# #)
      ev 0# = (# 1# | #)
      ev k = od (k -# 1#)
      od 0# = (# | 0## #)
      od k = case ev (k -# 1#) of (# i | #) -> (# i *# 2# | #); (# | w #) -> (# | plusWord# w 1## #)
  in case ev n of (# i | #) -> I# i; (# | w #) -> I# (word2Int# w)

thunks :: Int -> [Int]
thunks (I# n) =
  [ b1 (# n | | | | #), b1 (# n +# 1# | | | | #), b2 (# | wordToWord16# (int2Word# n) | | | #)
  , case (# n | #) :: (# Int# | Double# #) of (# x | #) -> I# x; (# | d #) -> I# (double2Int# d) ]

join1 :: Int -> Bool -> Int
join1 (I# n) c =
  let j :: Int# -> Int
      j k = b1 (# k | | | | #)
      {-# NOINLINE j #-}
  in case c of
       True -> case n of 0# -> j 1#; 1# -> j 2#; _ -> b1 (# | int2Word# n | | | #)
       False -> case (case n of 3# -> (# n | #); _ -> (# | 2.0## #)) :: (# Int# | Double# #) of
         (# x | #) -> j x
         (# | d #) -> j (double2Int# d)

poly :: forall (a :: TYPE 'IntRep). (a -> (# a | Char #)) -> a -> Int
poly f x = case f x of (# _ | #) -> 1; (# | c #) -> fromEnum c

-- The parameters of all constructors' workers have the same names. GHC goes through the types from last to first, so these are the last ones
-- that it sees: they can't be thunks. Those of `Strict` must be evaluated all the same.
data Raw = Raw Int# Double#

data Strict = Strict !Int !Char
mk :: (# Int | Char #) -> Strict
mk s = case s of (# i | #) -> Strict i 'c'; (# | c #) -> Strict 1 c

tupSum :: (# Int, (# Int# | (# Char, Word# #) #), Double# #) -> Int
tupSum (# a, s, d #) = case s of
  (# i | #) -> a + I# i
  (# | (# c, w #) #) -> fromEnum c + I# (word2Int# w) + I# (double2Int# d)

useTup :: Int -> Int
useTup n@(I# k) = tupSum (# n, (# k | #), 1.0## #) + tupSum (# n, (# | (# 'a', int2Word# k #) #), 2.0## #)

-- Two casts for each value ---------------------------------------------------------------------------------------------

type Two = (# Int8# | Word16# | Addr# #)

{-# NOINLINE c2 #-}
c2 :: Two -> Int
c2 s = case s of
  (# i | | #) -> I# (int8ToInt# i)
  (# | w | #) -> I# (word2Int# (word16ToWord# w))
  (# | | c #) -> case indexCharOffAddr# c 0# of 'a'# -> 1; _ -> 2

q1 :: Int8# -> Int
q1 x = let p = c2 (# x | | #)
           q = c2 (# plusInt8# x x | | #) + p
       in case c2 (# x | | #) of
            0 -> c2 (# x | | #) + q
            1 -> let r = c2 (# | | "x"# #) in r + r + p
            _ -> p + q + c2 (# subInt8# x x | | #)

q2 :: Int8# -> Addr# -> Int -> Int
q2 x a n =
  let go 0 = c2 (# x | | #)
      go m = case c2 (# | | a #) of
               3 -> back (m - 1)
               k -> k + c2 (# | | a #)
      back 0 = c2 (# | | a #)
      back m = let t = c2 (# | | plusAddr# a 1# #); u = case t of 3 -> c2 (# x | | #); _ -> c2 (# | | a #)
               in case t + c2 (# x | | #) of
                    7 -> u + c2 (# | | a #)
                    _ -> go (m - 1) + c2 (# x | | #)
      one = c2 (# x | | #)
  in case n of
       0 -> go one + (let z = c2 (# | | a #) in z * z + c2 (# x | | #))
       _ -> back one * c2 (# | | a #)

q3 :: Int8# -> Addr# -> [Int]
q3 x a = [c2 (# x | | #), c2 (# | | a #), let y = c2 (# x | | #) in y + c2 (# | | a #)]

q4 :: Int8# -> (Int -> Int) -> Int -> Int
q4 x f n = f (case f n of
                0 -> c2 (# x | | #)
                k | k > c2 (# x | | #) -> f (c2 (# x | | #))
                  | even k, odd (c2 (# x | | #)) -> c2 (# negateInt8# x | | #)
                _ -> 9) + case c2 (# x | | #) of { 0 -> 1; m -> f (m + c2 (# x | | #)) }

data P = P Int Int

q5 :: Int8# -> P -> P
q5 x (P a b) = case (case a of 0 -> c2 (# x | | #); _ -> let g y = c2 (# x | | #) + y in g (g b)) of
  5 -> P (c2 (# x | | #)) (case b of 0 -> c2 (# x | | #); _ -> 1)
  c -> case (case c of 9 -> (# x | | #); _ -> (# | | "q"# #)) of
         (# i | | #) -> P (c2 (# i | | #)) 0
         t -> P (c2 t) (c2 (# x | | #))

top1 = c2 (# intToInt8# 1# | | #)
top2 = (c2 (# intToInt8# 2# | | #), top1, top3)
top3 = \y -> case top2 of (p, q, _) -> c2 (# intToInt8# 3# | | #) + p + y
top4 = case top3 1 of 0 -> c2 (# intToInt8# 4# | | #); _ -> c2 (# | | "top"# #)

-- Join points without parameters that stand for an unboxed tuple with one field.
oneField :: Int -> Int -> (# Int #)
oneField x y = case (case x of { 0 -> False; 1 -> y > 2; 2 -> y > 4; _ -> y > 3 }) of
  False -> (# x + y * 2 + 1 #)
  True -> (# x - y #)
