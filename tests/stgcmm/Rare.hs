{-# LANGUAGE MagicHash, UnboxedTuples, UnboxedSums, GHCForeignImportPrim, UnliftedFFITypes, UnliftedDatatypes, StandaloneKindSignatures, DataKinds, InterruptibleFFI, BangPatterns #-}
-- | Programs for the parts of STG to Cmm that ordinary code seldom reaches. `run.sh` says how GHC compiled it.
--
-- Nothing here needs a C part (`capi`, `"wrapper"`, `foreign export`), because GHC would link that into the object file.
module Rare where

import Data.Kind (Type)
import GHC.Conc (par, pseq)
import GHC.Exts
import GHC.Int
import GHC.Word
import Foreign.Ptr (FunPtr, Ptr)

-- Arrays whose size is a literal are allocated without a call, if they are small.

bytesSmall, bytesOne, bytesNone, bytesLimit, bytesBig :: State# s -> (# State# s, MutableByteArray# s #)
bytesSmall s = newByteArray# 24# s
bytesOne s = newByteArray# 1# s
bytesNone s = newByteArray# 0# s
bytesLimit s = newByteArray# 128# s
bytesBig s = newByteArray# 129# s

arraySmall, arrayNone, arrayLimit, arrayBig :: a -> State# s -> (# State# s, MutableArray# s a #)
arraySmall x s = newArray# 3# x s
arrayNone x s = newArray# 0# x s
arrayLimit x s = newArray# 16# x s
arrayBig x s = newArray# 17# x s

smallSmall, smallNone, smallLimit, smallBig :: a -> State# s -> (# State# s, SmallMutableArray# s a #)
smallSmall x s = newSmallArray# 3# x s
smallNone x s = newSmallArray# 0# x s
smallLimit x s = newSmallArray# 16# x s
smallBig x s = newSmallArray# 17# x s

cloneLit, cloneNone, cloneBig :: Array# a -> Int# -> Array# a
cloneLit a i = cloneArray# a i 3#
cloneNone a i = cloneArray# a i 0#
cloneBig a i = cloneArray# a i 40#

cloneAtLit :: Array# a -> Array# a
cloneAtLit a = cloneArray# a 2# 5#

cloneMutLit, thawLike :: MutableArray# s a -> Int# -> State# s -> (# State# s, MutableArray# s a #)
cloneMutLit a i s = cloneMutableArray# a i 4# s
thawLike a i s = case freezeArray# a i 4# s of (# s1, f #) -> thawArray# f 0# 4# s1

smallCloneLit, smallCloneBig :: SmallArray# a -> Int# -> SmallArray# a
smallCloneLit a i = cloneSmallArray# a i 3#
smallCloneBig a i = cloneSmallArray# a i 40#

smallCloneMutLit, smallThawLike :: SmallMutableArray# s a -> Int# -> State# s -> (# State# s, SmallMutableArray# s a #)
smallCloneMutLit a i s = cloneSmallMutableArray# a i 4# s
smallThawLike a i s = case freezeSmallArray# a i 4# s of (# s1, f #) -> thawSmallArray# f 0# 4# s1

copyLit, copyNone, copyVar :: Array# a -> MutableArray# s a -> Int# -> State# s -> State# s
copyLit a m _ s = copyArray# a 1# m 2# 5# s
copyNone a m _ s = copyArray# a 1# m 2# 0# s
copyVar a m n s = copyArray# a 1# m 2# n s

copyMutLit :: MutableArray# s a -> MutableArray# s a -> Int# -> State# s -> State# s
copyMutLit a m i s = copyMutableArray# a i m 2# 5# s

copySmallLit, copySmallVar :: SmallArray# a -> SmallMutableArray# s a -> Int# -> State# s -> State# s
copySmallLit a m i s = copySmallArray# a i m 2# 5# s
copySmallVar a m n s = copySmallArray# a 1# m 2# n s

copySmallMutLit :: SmallMutableArray# s a -> SmallMutableArray# s a -> Int# -> State# s -> State# s
copySmallMutLit a m i s = copySmallMutableArray# a i m 2# 5# s

-- Two allocations around a call: some heap is given back.
aroundCall :: Int# -> (Int -> Int) -> State# s -> (# State# s, MutableByteArray# s, Int #)
aroundCall n f s = case newByteArray# 32# s of
  (# s1, a #) -> case f (I# n) of
    !y -> case newArray# 2# y s1 of (# s2, _ #) -> (# s2, a, y #)

-- Choices by literals.

byChar :: Char# -> Int
byChar 'a'# = 1
byChar 'b'# = 2
byChar 'c'# = 3
byChar 'z'# = 4
byChar '\x10ffff'# = 5
byChar _ = 0

byInt, byIntDense, byIntSparse :: Int# -> Int
byInt -9223372036854775808# = 1
byInt 9223372036854775807# = 2
byInt 0# = 3
byInt _ = 0
byIntDense -2# = 1
byIntDense -1# = 2
byIntDense 0# = 3
byIntDense 1# = 4
byIntDense 2# = 5
byIntDense 3# = 6
byIntDense 5# = 7
byIntDense _ = 0
byIntSparse 1# = 1
byIntSparse 1000# = 2
byIntSparse 1000000# = 3
byIntSparse 1000001# = 4
byIntSparse 1000002# = 5
byIntSparse 1000003# = 6
byIntSparse 1000004# = 7
byIntSparse -5# = 8
byIntSparse _ = 0

byWord :: Word# -> Int
byWord 0## = 1
byWord 18446744073709551615## = 2
byWord 77## = 3
byWord _ = 0

byWord8 :: Word8 -> Int
byWord8 = \case' -> case case' of { 0 -> 1; 255 -> 2; 3 -> 3; 4 -> 4; 5 -> 5; 6 -> 6; _ -> 0 }

byInt8 :: Int8 -> Int
byInt8 x = case x of { -128 -> 1; 127 -> 2; 3 -> 3; 4 -> 4; 5 -> 5; 6 -> 6; _ -> 0 }

byInt16 :: Int16 -> Int
byInt16 x = case x of { -32768 -> 1; 32767 -> 2; _ -> 0 }

byInt32 :: Int32 -> Int
byInt32 x = case x of { -2147483648 -> 1; 2147483647 -> 2; _ -> 0 }

byInt64 :: Int64 -> Int
byInt64 x = case x of { -2147483649 -> 1; 21474836470 -> 2; _ -> 0 }

byWord64 :: Word64 -> Int
byWord64 x = case x of { 0 -> 1; 0xffffffffffffffff -> 2; 12 -> 3; _ -> 0 }

byAddr :: Addr# -> Int
byAddr a = case eqAddr# a nullAddr# of { 1# -> 1; _ -> 0 }

-- Types with up to and over seven constructors: the pointer tag says it all, or only that there are more.

data Two = TwoA Int | TwoB
data Six = S1 | S2 Int | S3 | S4 Int Int | S5 | S6
data Seven = V1 | V2 Int | V3 | V4 Int Int | V5 | V6 | V7 Int
data Nine = N1 | N2 Int | N3 | N4 Int Int | N5 | N6 | N7 Int | N8 | N9 Int
data Many = M1 | M2 | M3 | M4 | M5 | M6 | M7 | M8 | M9 | M10 | M11 | M12 | M13 | M14 | M15 | M16 | M17 | M18 deriving (Eq, Ord, Enum, Show, Bounded)

six :: Six -> Int
six x = case x of { S1 -> 1; S2 n -> n; S3 -> 3; S4 a b -> a + b; S5 -> 5; S6 -> 6 }

seven, sevenSome :: Seven -> Int
seven x = case x of { V1 -> 1; V2 n -> n; V3 -> 3; V4 a b -> a + b; V5 -> 5; V6 -> 6; V7 n -> n }
sevenSome x = case x of { V2 n -> n; V7 n -> n; _ -> 0 }

nine, nineLow, nineHigh, nineBoth, nineOne :: Nine -> Int
nine x = case x of { N1 -> 1; N2 n -> n; N3 -> 3; N4 a b -> a + b; N5 -> 5; N6 -> 6; N7 n -> n; N8 -> 8; N9 n -> n }
nineLow x = case x of { N2 n -> n; N3 -> 3; _ -> 0 }
nineHigh x = case x of { N8 -> 8; N9 n -> n; _ -> 0 }
nineBoth x = case x of { N2 n -> n; N9 n -> n; _ -> 0 }
nineOne x = case x of { N7 n -> n; _ -> 0 }

nineAll :: Nine -> Int
nineAll x = case x of { N1 -> 1; N2 n -> n; N3 -> 3; N4 a b -> a + b; N5 -> 5; N6 -> 6; N7 n -> n; N8 -> 8; _ -> 9 }

many :: Many -> Int
many x = case x of { M1 -> 1; M7 -> 7; M8 -> 8; M17 -> 17; M18 -> 18; _ -> 0 }

manyHigh :: Many -> Int
manyHigh x = case x of { M9 -> 1; M10 -> 7; M11 -> 8; M12 -> 17; M13 -> 18; M14 -> 1; M15 -> 2; _ -> 0 }

-- Results that go to a join point, to several registers, to nowhere.

joined :: Bool -> Int -> Int -> Int
joined b x y =
  let j a = a * x + y
      {-# NOINLINE j #-}
  in if b then j (x + 1) else j (y + 2)

tuples :: Int# -> (# Int#, Double#, Int, (# #) #) -> (# Double#, Int# #)
tuples n (# a, d, i, _ #) = case i of I# k -> (# d, a +# n +# k #)

sums :: (# Int# | Double# | Int #) -> (# Int | (# Int#, Char# #) #)
sums (# n | | #) = (# I# n | #)
sums (# | d | #) = (# | (# double2Int# d, 'x'# #) #)
sums (# | | i #) = (# i | #)

nothing :: State# s -> (# #) -> (# State# s, (# #) #)
nothing s u = (# s, u #)

voidArg :: ((# #) -> Int) -> Int
voidArg f = f (# #)

manyArgs :: (Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int) -> Int -> Int
manyArgs f x = f x x x x x x x x

manyMixed :: (Int -> Int# -> Double# -> Float# -> Int -> State# RealWorld -> Word8# -> Int -> (# State# RealWorld, Int #)) -> Int -> State# RealWorld -> (# State# RealWorld, Int #)
manyMixed f x s = f x 1# 2.0## 3.0# x s (wordToWord8# 4##) x

-- More arguments than registers.
wide :: Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int -> Int# -> Double# -> Double# -> Double# -> Double# -> Double# -> Float# -> Float# -> Float# -> Float# -> Float# -> Int
wide a b c d e f g h i j k l m n o p q r s = a + b + c + d + e + f + g + h + I# (i +# double2Int# (j +## k +## l +## m +## n) +# float2Int# (o `plusFloat#` p `plusFloat#` q `plusFloat#` r `plusFloat#` s))

callWide :: Int -> Int
callWide x = wide x x x x x x x x 1# 1.0## 2.0## 3.0## 4.0## 5.0## 1.0# 2.0# 3.0# 4.0# 5.0# + 1

overApplied :: (Int -> Int -> Int) -> Int -> Int
overApplied f x = (twice f x) x x x

twice :: (Int -> Int -> Int) -> Int -> Int -> Int -> Int -> Int
twice f x a b c = f x (f a (f b c))
{-# NOINLINE twice #-}

over :: Int -> Int
over x = (known x) x x

known :: Int -> (Int -> Int -> Int)
known x = if x > 3 then \a b -> a + b + x else \a _ -> a
{-# NOINLINE known #-}

-- Tags.

tagOfTwo :: Two -> Int
tagOfTwo x = I# (dataToTag# x)

tagOfNine :: Nine -> Int
tagOfNine !x = I# (dataToTag# x)

tagOfMany :: Many -> Bool
tagOfMany x = case dataToTag# x of { 3# -> True; _ -> False }

fromTag :: Int# -> Many
fromTag n = tagToEnum# n

toBool :: Int# -> Bool
toBool n = tagToEnum# n

isLess :: Int# -> Int# -> Bool
isLess a b = isTrue# (a <# b)

lessCase :: Int# -> Int# -> Int -> Int
lessCase a b x = case a <# b of { 1# -> x; _ -> x + 1 }

-- Unlifted types of our own, and closures that need no evaluation.

type UList :: Type -> UnliftedType
data UList a = UNil | UCons a (UList a)

ulength :: UList a -> Int -> Int
ulength UNil n = n
ulength (UCons _ r) n = ulength r (n + 1)

ulet :: Int -> Int
ulet x = let u = UCons x UNil in ulength u 0

data Strict = Strict !Int !Two {-# UNPACK #-} !Double Float

strict :: Strict -> Int
strict (Strict a b _ _) = case b of { TwoA n -> a + n; TwoB -> a }

makeStrict :: Int -> Two -> Strict
makeStrict a b = Strict a b 1.5 2.5

data Small = Small {-# UNPACK #-} !Word8 {-# UNPACK #-} !Int16 {-# UNPACK #-} !Float {-# UNPACK #-} !Word8 Int

small :: Small -> Small
small (Small a b c d e) = Small d b c a e

staticSmall :: Small
staticSmall = Small 1 (-2) 3.5 4 5

-- Selector thunks and thunks of several kinds.

selectors :: (Int, Int) -> (Int, Int)
selectors p = let { a = fst' p; b = case p of (_, y) -> y } in (a, b)

fst' :: (a, b) -> a
fst' (a, _) = a
{-# NOINLINE fst' #-}

data Wide = Wide Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int Int

lastOf :: Wide -> [Int]
lastOf w = [case w of Wide _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ z _ -> z, case w of Wide _ _ _ _ _ _ _ _ _ _ _ _ _ _ z _ _ _ -> z]

loops :: Int -> [Int]
loops n = let { xs = n : ys; ys = n : zs; zs = f 3 ; f k = if k == n then xs else f (k + 1) } in xs

localFun :: Int -> [Int] -> [Int]
localFun n = map (\x -> x + n)

sparks :: Int -> Int -> Int
sparks a b = a `par` (b `pseq` a + b)

sparkIt :: a -> State# RealWorld -> (# State# RealWorld, a #)
sparkIt x s = spark# x s

evaluated :: a -> State# RealWorld -> (# State# RealWorld, a #)
evaluated x s = seq# x s

evaluatedCase :: Int -> State# RealWorld -> (# State# RealWorld, Int #)
evaluatedCase x s = case seq# x s of (# s1, I# n #) -> (# s1, I# (n +# 1#) #)

-- C and hand-written Cmm.

foreign import ccall unsafe "math.h sin" sinU :: Double# -> Double#
foreign import ccall safe "math.h cos" cosS :: Double -> IO Double
foreign import ccall interruptible "unistd.h sleep" sleepI :: Word32 -> IO Word32
foreign import ccall unsafe "math.h fabs" fabsC :: Double -> Double
foreign import ccall "&environ" environ :: Ptr ()
foreign import ccall "&free" freePtr :: FunPtr (Ptr a -> IO ())
foreign import ccall "dynamic" callIt :: FunPtr (Int -> IO Int) -> Int -> IO Int
foreign import ccall unsafe "string.h memcpy" memcpyArr :: MutableByteArray# s -> ByteArray# -> Word# -> IO (Ptr ())
foreign import ccall unsafe "string.h memcmp" cmpArr :: ByteArray# -> ByteArray# -> Word# -> Int#
foreign import ccall unsafe "rare_array" onArray :: Array# a -> MutableArray# s a -> SmallArray# a -> SmallMutableArray# s a -> Int#
foreign import ccall unsafe "stdlib.h abort" abortIt :: IO ()
foreign import ccall unsafe "string.h strlen" strlenLit :: Addr# -> Word#
foreign import ccall unsafe "rare_small" smallOnes :: Int8 -> Word16 -> Float -> Word32# -> Int16
foreign import prim "stg_paniczh" panicIt :: Addr# -> (# #)
foreign import prim "stg_foozh" fooIt :: Any -> Int# -> Double# -> (# Int#, Any #)

stringLength :: () -> Int
stringLength _ = I# (word2Int# (strlenLit "hello"#) +# word2Int# (strlenLit "wor\0ld"#))

aroundC :: Double -> Int -> IO (Double, Int)
aroundC d n = do
  D# r <- cosS d
  pure (D# (sinU r), n + 1)

panicThen :: Int -> (# #)
panicThen _ = panicIt "message"#

fooThen :: a -> Int -> Int
fooThen x (I# n) = case fooIt (unsafeCoerce# x) n 1.0## of (# m, _ #) -> I# (m +# 1#)

-- Arithmetic whose results are several.

arith :: Int# -> Int# -> Word# -> Word# -> (# Int#, Int#, Word#, Word#, Word#, Word# #)
arith a b c d = case quotRemInt# a b of
  (# q, r #) -> case timesWord2# c d of
    (# h, l #) -> case quotRemWord2# h l d of
      (# q2, r2 #) -> case addIntC# q r of
        (# s, _ #) -> case subWordC# q2 r2 of
          (# t, _ #) -> case plusWord2# c d of
            (# u, v #) -> case timesInt2# a b of (# _, x, _ #) -> (# s, x, t, u, v, l #)

shifts :: Int# -> Word# -> (# Int#, Word# #)
shifts n w = (# uncheckedIShiftL# n 3# +# uncheckedIShiftRA# n 2# +# uncheckedIShiftRL# n 1#, uncheckedShiftL# w 5# `or#` uncheckedShiftRL# w 6# #)

fused :: Double# -> Double# -> Double# -> Float# -> Float# -> Float# -> (# Double#, Double#, Double#, Double#, Float#, Float#, Float#, Float# #)
fused a b c x y z = (# fmaddDouble# a b c, fmsubDouble# a b c, fnmaddDouble# a b c, fnmsubDouble# a b c, fmaddFloat# x y z, fmsubFloat# x y z, fnmaddFloat# x y z, fnmsubFloat# x y z #)

-- Allocation in only some of the alternatives, and in a loop.

allocSome :: Int -> Int -> [Int]
allocSome a b = case a of
  0 -> []
  1 -> [b]
  2 -> let c = a + b in [c, b]
  _ -> a : allocSome (a - 1) b

loopBytes :: Int# -> MutableByteArray# s -> State# s -> State# s
loopBytes 0# _ s = s
loopBytes n a s = case writeIntArray# a n (n *# 2#) s of s1 -> loopBytes (n -# 1#) a s1

-- Which alternative GHC runs first. Where a call of a local loop changes several variables, it looks at uniques.

data Tree a = None | Bin !Int (Tree a) | Tip !Int | Under (Tree a) | More !Int a (Tree a)

pick :: Tree a -> Int -> (# Tree a #)
pick t _ = (# t #)
{-# NOINLINE pick #-}

same :: a -> Int -> a
same x _ = x
{-# NOINLINE same #-}

laterFirst :: Int -> Int -> Tree a -> Int
laterFirst !a !b t0 = go a b t0
  where
    go x y (Bin _ t) = case pick t x of (# u #) -> go (x + 1) (y + 2) u
    go x y (More _ _ t) = go x (y + 3) t
    go _ _ _ = 0

nestedLater :: Int -> Int -> a -> Tree a -> Int
nestedLater !a !b z0 t0 = go a b z0 t0
  where
    go x y z (Bin n t) = case same z x of
      !u -> case pick t n of (# v #) -> case v of { None -> go x (y + 1) u t; _ -> case same u n of !w -> go (x + 1) (y + 2) w t }
    go x y z (More n a t) = case t of
      None -> case same z n of !u -> go n (y + 3) u t
      Bin _ _ -> go x (y + 3) a t
      _ -> go x (y + 4) z t
    go x y z (Under t) = go (x + 1) y z t
    go _ _ _ _ = 0

laterInScrutinee :: Int -> Int -> a -> Tree a -> Tree a -> Int
laterInScrutinee !a !b z0 t0 s0 = go a b z0 t0 s0
  where
    go x y z (Bin n t) s =
      case (let inner !k !l (Bin _ r) = inner (k + 1) (l + 2) r
                inner k l (Under r) = case pick r l of (# u #) -> inner (l + 1) (k + 2) u
                inner _ _ _ = s
            in case pick s n of (# v #) -> inner x (y + 1) v) of
        None -> go x (y + 5) z t s
        Bin _ r -> case pick r x of (# v #) -> go (x + 1) (y + 2) z v s
        Under r -> go (x + 3) (y + 2) z r s
        _ -> 3
    go x y z (More _ _ t) s = go x (y + 3) z t s
    go x y z (Under t) s = case same z x of !u -> go (x + 1) y u t s
    go _ _ _ _ _ = 0

-- An array copied at a place that is a literal: GHC looks at the place, so the register that has it gets its number before those of the code around it.

data Row s a = Row (MutableArray# s a) (SmallMutableArray# s a)

copyInRow, copySmall :: Row s a -> State# s -> State# s
copyInRow (Row m _) s = case copyMutableArray# m 5# m 7# 8# s of s1 -> copyMutableArray# m 0# m 3# 2# s1
copySmall (Row _ m) s = copySmallMutableArray# m 1# m 2# 3# s

copyBetween :: Row s a -> Row s a -> Int -> State# s -> State# s
copyBetween x y (I# i) s = case x of { Row m _ -> case y of { Row n _ -> case copyMutableArray# m 5# n i 8# s of s1 -> copyMutableArray# n i m 7# 8# s1 } }
