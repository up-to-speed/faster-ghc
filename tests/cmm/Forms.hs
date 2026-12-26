{-# LANGUAGE CApiFFI, InterruptibleFFI, MagicHash, UnboxedSums, UnboxedTuples #-}
-- | What the passes over Cmm tell apart: every shape of switch, large and small stack frames and bitmaps, safe foreign
-- calls, loops, static reference tables of all sizes, and every kind of info table.
module Forms where

import Control.Exception
import Control.Monad
import Control.Monad.ST
import Data.Char (toUpper)
import Data.Int
import Data.IORef
import Data.List (sortBy)
import Data.STRef
import Data.Word
import Foreign
import Foreign.C.Types
import GHC.Exts
import GHC.IO (IO (..))
import GHC.Word (Word8 (..))

-- Switches ------------------------------------------------------------------------------------------------------------

data Seven = A | B | C | D | E | F | G deriving Enum

dense, sparse, gaps, negative, pair, onlyOne :: Int# -> Int#
dense x = case x of { 0# -> 5#; 1# -> 7#; 2# -> 1#; 3# -> 9#; 4# -> 2#; 5# -> 8#; 6# -> 3#; _ -> 0# }
sparse x = case x of { 3# -> 5#; 100# -> 7#; 2000# -> 1#; 30000# -> 9#; 400000# -> 2#; _ -> 0# }
gaps x = case x of
  { 10# -> 1#; 11# -> 1#; 12# -> 1#; 13# -> 2#; 14# -> 1#; 20# -> 3#; 21# -> 4#; 22# -> 5#; 23# -> 6#; 24# -> 7#; 25# -> 8#
  ; 40# -> 1#; 41# -> 2#; 100# -> 9#; _ -> 0# }
negative x = case x of { -3# -> 5#; -2# -> 7#; -1# -> 1#; 0# -> 9#; 1# -> 2#; 2# -> 8#; -100# -> 11#; _ -> 0# }
pair x = case x of { 5# -> 1#; 6# -> 1#; _ -> 0# }
onlyOne x = case x of { 9# -> 1#; _ -> x }

unsignedOnes :: Word# -> Int#
unsignedOnes x = case x of
  { 0## -> 5#; 1## -> 7#; 2## -> 1#; 18446744073709551615## -> 9#; 18446744073709551614## -> 2#; 9223372036854775808## -> 4#
  ; _ -> 0# }

small :: Int8 -> Word8 -> Int16 -> Word64 -> Int64 -> Int
small a b c d e = f a + g b + h c + i d + j e
  where
    f x = case x of { -128 -> 1; 127 -> 2; 0 -> 3; 5 -> 4; 6 -> 6; 7 -> 9; 8 -> 1; _ -> 0 }
    g x = case x of { 255 -> 1; 0 -> 3; 254 -> 9; _ -> 0 }
    h x = case x of { 1000 -> 1; 1001 -> 3; 1002 -> 9; 1003 -> 2; 1004 -> 5; 1005 -> 8; _ -> 0 }
    i x = case x of { 0xffffffffffffffff -> 1; 1 -> 3; _ -> 0 }
    j x = case x of { -9223372036854775808 -> 1; 9223372036854775807 -> 3; _ -> 0 }

onLiteral :: Int
onLiteral = case 3# of { 1# -> 5; 2# -> 6; 3# -> 9; 4# -> 1; 5# -> 2; 6# -> 7; _ -> 0 }

-- Alternatives that do nothing but go to a join point.
joins :: Seven -> Int# -> (Int -> Int) -> Int
joins s n f =
  let j (# #) = case f (I# n) of { 3 -> 4; m -> m + 1 }
      k (# #) = f 9
  in case s of
       A -> j (# #)
       B -> j (# #)
       C -> k (# #)
       D -> f (I# (n +# 1#))
       E -> 5
       F -> k (# #)
       G -> case f 1 of
         p@(I# q) -> case f 2 of
           I# 0# -> k (# #)
           I# i -> case i of
             { 1# -> j (# #); 2# -> p; 3# -> j (# #); 4# -> p; 5# -> 5; 6# -> j (# #); 7# -> case q of { 4# -> 6; _ -> p }; 8# -> 5; _ -> k (# #) }

-- Alternatives that differ in Core, and don't in Cmm.
sameWay, sameWays :: (Int -> Int) -> Int# -> MutableByteArray# RealWorld -> State# RealWorld -> (# State# RealWorld, Int #)
sameWay f c m s0 = case writeIntArray# m 0# c s0 of
  s1 -> let j s = case readIntArray# m 1# s of
              (# s2, v #) -> case f (I# v) of { 3 -> (# s2, 5 #); 4 -> (# s1, f 7 #); n -> (# s2, f (n + I# c) #) }
        in case c ># 3# of { 1# -> j s0; _ -> j s1 }
sameWays f c m s0 = case writeIntArray# m 0# c s0 of
  s1 -> let j s = case readIntArray# m 1# s of
              (# s2, v #) -> case f (I# v) of { 3 -> (# s2, 5 #); 4 -> (# s1, f 7 #); n -> (# s2, f (n + I# c) #) }
        in case c of { 1# -> j s0; 2# -> j s1; 3# -> j s0; 4# -> j s1; 5# -> j s0; 6# -> j s1; _ -> j s0 }

letters :: Char -> Int
letters c = case c of
  { 'a' -> 1; 'b' -> 2; 'c' -> 3; 'd' -> 4; 'e' -> 5; 'x' -> 9; 'y' -> 9; 'z' -> 9; '0' -> 20; '1' -> 21; '\1114111' -> 7
  ; _ -> 0 }

seven :: Seven -> Seven -> Int
seven A B = 1
seven B _ = 2
seven C D = 3
seven C _ = 9
seven D x = fromEnum x
seven E _ = 5
seven F _ = 5
seven _ G = 6
seven _ _ = 7

data Wide = W0 | W1 Int | W2 Int Int | W3 Int# Double# | W4 [Wide] | W5 {-# UNPACK #-} !Double Char | W6 !Word8 | W7 | W8 Wide | W9
  deriving Eq

wide :: Wide -> Int
wide w = case w of
  W0 -> 0
  W1 a -> a
  W2 a b -> a * b
  W3 a _ -> I# a
  W4 xs -> sum (map wide xs)
  W5 d _ -> truncate d
  W6 b -> fromIntegral b
  W8 x -> wide x + 1
  _ -> 7

sums :: (# Int | Double# | (# #) | (# Char, Int# #) #) -> Int
sums s = case s of
  (# n | | | #) -> n
  (# | d | | #) -> I# (double2Int# d)
  (# | | (# #) | #) -> 3
  (# | | | (# c, i #) #) -> fromEnum c + I# i

-- The stack -----------------------------------------------------------------------------------------------------------

-- Everything read here is live over the calls that follow: more than 64 words, some of them no pointers.
deep :: (Int -> IO Int) -> (Int -> IO Double) -> IO Double
deep next real = do
  [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9] <- mapM next [0 .. 9]
  I# b0 <- next 10; I# b1 <- next 11; I# b2 <- next 12; I# b3 <- next 13; I# b4 <- next 14; I# b5 <- next 15
  D# c0 <- real 20; D# c1 <- real 21; D# c2 <- real 22; D# c3 <- real 23; D# c4 <- real 24; D# c5 <- real 25
  d0 <- next 30; d1 <- next 31; d2 <- next 32; d3 <- next 33; d4 <- next 34; d5 <- next 35; d6 <- next 36; d7 <- next 37
  d8 <- next 40; d9 <- next 41; e0 <- next 42; e1 <- next 43; e2 <- next 44; e3 <- next 45; e4 <- next 46; e5 <- next 47
  I# f0 <- next 50; I# f1 <- next 51; I# f2 <- next 52; I# f3 <- next 53; I# f4 <- next 54; I# f5 <- next 55
  g0 <- next 60; g1 <- next 61; g2 <- next 62; g3 <- next 63; g4 <- next 64; g5 <- next 65; g6 <- next 66; g7 <- next 67
  g8 <- next 70; g9 <- next 71; h0 <- next 72; h1 <- next 73; h2 <- next 74; h3 <- next 75; h4 <- next 76; h5 <- next 77
  W8# i0 <- fromIntegral <$> next 80
  F# i1 <- realToFrac <$> real 81
  j <- next 99
  let m = sum [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, d0, d1, d2, d3, d4, d5, d6, d7, d8, d9, e0, e1, e2, e3, e4, e5, j]
      n = sum [g0, g1, g2, g3, g4, g5, g6, g7, g8, g9, h0, h1, h2, h3, h4, h5]
      o = I# (b0 +# b1 +# b2 +# b3 +# b4 +# b5 +# f0 +# f1 +# f2 +# f3 +# f4 +# f5 +# word2Int# (word8ToWord# i0))
  return (D# (c0 +## c1 +## c2 +## c3 +## c4 +## c5 +## float2Double# i1) + fromIntegral (m + n + o))

loop :: (Int -> Bool) -> Int# -> Int# -> [Int] -> Int#
loop _ acc 0# _ = acc
loop p acc n xs = case xs of
  [] -> acc
  y : ys | p y -> loop p (acc +# n) (n -# 1#) ys
         | I# z <- y -> go z ys
  where
    go 0# ys = loop p acc (n -# 1#) ys
    go k ys = if p (I# k) then go (k -# 1#) ys else acc

results :: Int -> Double -> (# Int, Double#, Word8#, Int #)
results n (D# d) = (# n + 1, d, wordToWord8# 3##, n #)

useResults :: Int -> Int
useResults n = case results n 3 of (# a, b, c, d #) -> a + I# (double2Int# b) + I# (word2Int# (word8ToWord# c)) + d

manyArguments :: Int -> Int -> Int -> Int -> Int -> Int -> Double# -> Int -> Float# -> Word16# -> Int -> Int -> Int
manyArguments a b c d e f g h i j k l = a + b + c + d + e + f + h + k + l + I# (double2Int# (g +## float2Double# i)) + I# (word2Int# (word16ToWord# j))

useMany :: (Int -> Int) -> Int -> Int
useMany f x = f (manyArguments x 2 3 4 5 6 7.0## 8 9.0# (wordToWord16# 10##) 11 x) + x

-- Foreign calls -------------------------------------------------------------------------------------------------------

foreign import ccall safe "math.h fma" safeFma :: Double -> Double -> Double -> IO Double
foreign import ccall safe "math.h fmaf" safeFmaf :: Float -> Float -> Float -> IO Float
foreign import ccall interruptible "unistd.h usleep" sleep :: CUInt -> IO CInt
foreign import ccall unsafe "math.h fma" fastFma :: Double -> Double -> Double -> Double
foreign import ccall safe "stdlib.h abs" safeAbs :: CInt -> CInt
foreign import ccall safe "stdlib.h free" safeFree :: Ptr a -> IO ()
foreign import ccall "&free" finalizer :: FunPtr (Ptr a -> IO ())
foreign import ccall "dynamic" callIt :: FunPtr (Int8 -> Word16 -> Float -> IO Int64) -> Int8 -> Word16 -> Float -> IO Int64
foreign import ccall "wrapper" wrapIt :: (Int8 -> Word16 -> Float -> IO Int64) -> IO (FunPtr (Int8 -> Word16 -> Float -> IO Int64))
foreign import capi safe "stdio.h puts" putLine :: Ptr CChar -> IO CInt

foreignCalls :: Double -> Int -> IO Double
foreignCalls x n = do
  a <- safeFma x x 1
  b <- if n > 3 then safeFma a x 2 else return x
  _ <- sleep (fromIntegral n)
  e <- safeFmaf 1 2 3
  c <- allocaBytes 16 $ \p -> poke p a >> peekByteOff p 0
  f <- wrapIt (\i w g -> return (fromIntegral i + fromIntegral w + truncate g))
  d <- callIt f 1 2 3
  freeHaskellFunPtr f
  when (n == 5) $ safeFree nullPtr
  return (realToFrac e + fastFma a b c + fromIntegral d + fromIntegral (safeAbs (fromIntegral n)))

-- Primitives with results on the heap, and exceptions.
arrays :: Int -> Int
arrays (I# n) = case runRW# (\s0 -> case newByteArray# (n *# 8#) s0 of
  (# s1, b #) -> case writeIntArray# b 0# n s1 of
    s2 -> case newArray# n 'x' s2 of
      (# s3, m #) -> case writeArray# m 0# 'y' s3 of
        s4 -> case unsafeFreezeArray# m s4 of
          (# s5, z #) -> case readIntArray# b 0# s5 of
            (# s6, r #) -> (# s6, I# (r +# sizeofArray# z) #)) of (# _, v #) -> v

handled :: IORef Int -> IO Int
handled r = (do { n <- readIORef r; when (n > 3) (throwIO (userError "big")); return n })
  `catch` (\e -> do { putStrLn (show (e :: IOException)); return 0 })
  `finally` modifyIORef r (+ 1)

-- Static reference tables ---------------------------------------------------------------------------------------------

c00, c01, c02, c03, c04, c05, c06, c07, c08, c09, c10, c11, c12, c13, c14, c15, c16, c17, c18, c19, c20, c21, c22,
  c23, c24, c25, c26, c27, c28, c29, c30, c31, c32, c33, c34, c35 :: [Int]
c00 = f0 0; c01 = f0 1; c02 = f0 2; c03 = f0 3; c04 = f0 4; c05 = f0 5; c06 = f0 6; c07 = f0 7; c08 = f0 8
c09 = f0 9; c10 = f0 10; c11 = f0 11; c12 = f0 12; c13 = f0 13; c14 = f0 14; c15 = f0 15; c16 = f0 16; c17 = f0 17
c18 = f0 18; c19 = f0 19; c20 = f0 20; c21 = f0 21; c22 = f0 22; c23 = f0 23; c24 = f0 24; c25 = f0 25; c26 = f0 26
c27 = f0 27; c28 = f0 28; c29 = f0 29; c30 = f0 30; c31 = f0 31; c32 = f0 32; c33 = f0 33; c34 = f0 34; c35 = f0 35

f0 :: Int -> [Int]
f0 n = [length (show n)]

-- Tables of 36, 17, 16, 2 and 1 entries, some of them parts of others. Those of functions that aren't top-level are objects
-- of their own, and no object has more than 16 entries.
allOf, seventeen, sixteen, twoOf, sameTwo, oneOf, sameOne, both :: Int -> [[Int]]
allOf n = [[n],
  c00, c01, c02, c03, c04, c05, c06, c07, c08, c09, c10, c11, c12, c13, c14, c15, c16, c17, c18, c19, c20, c21, c22,
  c23, c24, c25, c26, c27, c28, c29, c30, c31, c32, c33, c34, c35]
seventeen n = [[n],
  c03, c04, c05, c06, c07, c08, c09, c10, c11, c12, c13, c14, c15, c16, c17, c18, c19]
sixteen n = [[n],
  c20, c21, c22, c23, c24, c25, c26, c27, c28, c29, c30, c31, c32, c33, c34, c35]
twoOf n = if n > 3 then [c03, c04] else [c04]
sameTwo n = if n > 4 then [c04, c03] else [c03]
oneOf n = [n] : c19 : [[n]]
sameOne n = if n > 2 then [c19] else []
both n = oneOf (n + 1) ++ sameOne n

inner :: (([Int] -> [[Int]]) -> Int) -> [Int]
inner use = [use (\n -> [n,
  c01, c02, c03, c04, c05, c06, c07, c08, c09, c10, c11, c12, c13, c14, c15, c16, c17, c18, c19, c20, c21, c22, c23,
  c24, c25, c26, c27, c28, c29, c30, c31, c32, c33, c34, c35]), use (\n -> [n,
  c02, c03, c04, c05, c06, c07, c08, c09, c10, c11, c12, c13, c14, c15, c16, c17, c18, c19]), use (\n -> [n,
  c04, c05, c06, c07, c08, c09, c10, c11, c12, c13, c14, c15, c16, c17, c18, c19]), use (\n -> [n, c03])]

-- Functions and values that need each other.
evens, odds :: Int -> Bool
evens 0 = null c05
evens n = odds (n - 1)
odds 0 = null c06
odds n = evens (n - 1)

data Node = Node { value :: Int, out :: [Node], act :: Int -> Int }

nodeA, nodeB :: Node
nodeA = Node 1 [nodeB] (+ length c07)
nodeB = Node 2 [nodeA, nodeB] (\n -> if evens n then value nodeA else length (out nodeB))

ring :: [Int]
ring = 1 : 2 : ring

local :: Int -> [Int] -> ([Int], Int -> [Int], [Int])
local n xs = (ys, f, zs)
  where
    ys = map (+ n) (c08 ++ zs)
    f m = m : zs ++ g m
    g m = if m == 0 then c09 else f (m - 1)
    zs = sortBy (\a b -> compare (b + length c10) (a + n)) (xs ++ take 3 ys)

-- Closures ------------------------------------------------------------------------------------------------------------

type T = Int
data Big = Big T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T T
newtype Fun = Fun (Int -> Int)
data Mixed = Mixed Int Double# Int# Char Word8# deriving Eq
class Shape a where { area :: a -> Double; name :: a -> String; name _ = "shape"; scale :: Double -> a -> a }
instance Shape Double where { area x = x * x; scale = (*) }
instance (Shape a, Shape b) => Shape (a, b) where
  area (x, y) = area x + area y
  name (x, y) = name x ++ map toUpper (name y)
  scale k (x, y) = (scale k x, scale k y)

statics :: ([Int], Maybe Char, Mixed, (Int, Int), Either Fun Int, Double, Integer, Integer)
statics = ([1, 2, 3], Just 'x', Mixed 1 2.0## 3# 'c' (wordToWord8# 4##), (300, 17), Left (Fun (+ 1)), 2.5, 7, 123456789012345678901234567890)

-- Fields so far back that the runtime system has no thunk for them.
back :: Big -> (Maybe Int, Maybe Int)
back b = (Just x, Just y) where { ~(Big _ _ y _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ x _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _) = b }

selectors :: (Int, (Int, [Int])) -> (Int, [Int], Int)
selectors p = (a, c, b) where { ~(a, ~(b, c)) = p }

captures :: Int -> Int# -> Double# -> Word8# -> Int -> Int -> (Int -> Int, Int, Double -> Double)
captures a b c d e f = (\x -> x + a + I# b + e, a + I# (double2Int# c) + I# (word2Int# (word8ToWord# d)) + f, \y -> y + D# c)

oddArguments :: Double# -> Int -> Float# -> Int -> Int# -> [Int] -> Double# -> Int -> Int
oddArguments a b c d e f g h = I# (double2Int# (a +## float2Double# c +## g) +# e) + b + d + h + length f

partly :: Int -> [Int -> Int]
partly n = [manyArguments n n n n n n 1.0## n 2.0# (wordToWord16# 3##) n, oddArguments 1.0## n 2.0# n 3# [] 4.0##, (+ n), (`subtract` n)]

letNoEscape :: Int -> Int -> Int
letNoEscape a b =
  let j x = if x > 10 then x * a else x + b
      k x y = case y of { 0 -> j x; _ -> j (x + y) }
  in case a of { 1 -> j 5; 2 -> k 3 b; 3 -> k b a; _ -> if b > a then j b else k a a }

inST :: [Int] -> Int
inST xs = runST (do { r <- newSTRef 3; mapM_ (\x -> modifySTRef r (+ x)) xs; readSTRef r })
