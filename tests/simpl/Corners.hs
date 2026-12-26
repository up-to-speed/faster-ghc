{-# LANGUAGE MagicHash, UnboxedTuples, UnboxedSums, GADTs, TypeFamilies, DataKinds, PolyKinds, RankNTypes, BangPatterns, PatternSynonyms, ViewPatterns,
    ScopedTypeVariables, TypeApplications, LinearTypes, StandaloneKindSignatures, ImplicitParams, UndecidableInstances, FlexibleContexts, FlexibleInstances,
    MultiParamTypeClasses, FunctionalDependencies, DefaultSignatures, DerivingVia, DeriveTraversable, StandaloneDeriving, QuantifiedConstraints, LambdaCase,
    MultiWayIf, ExistentialQuantification, UnliftedNewtypes, UnliftedDatatypes, EmptyCase, EmptyDataDeriving, NPlusKPatterns, NegativeLiterals, TypeOperators,
    AllowAmbiguousTypes, RecordWildCards, NamedFieldPuns, ConstraintKinds #-}
-- Rare forms of Core for the simple optimiser, the simplifier and tidying.
module Corners
  ( module Corners, magic1 ) where

import Control.Exception (assert)
import Data.Coerce (coerce)
import Data.Kind (Constraint, Type)
import Data.Type.Equality ((:~:) (..), (:~~:) (..))
import Data.Typeable (Typeable, typeRep, Proxy (..))
import GHC.CString (cstringLength#, unpackAppendCString#, unpackCString#, unpackCStringUtf8#, unpackFoldrCString#)
import GHC.Exts
import GHC.Magic (noinline, oneShot, runRW#)
import GHC.Base (eqString)
import GHC.IO (IO (..))
import GHC.ST (ST (..), runST)
import GHC.Stack (HasCallStack, callStack, getCallStack)
import System.IO.Unsafe (unsafePerformIO)
import Unsafe.Coerce (unsafeCoerce, unsafeEqualityProof, UnsafeEquality (..))

-- ---- What GHC knows by name ----

magic1, magic2 :: Int -> Int
magic1 x = inline small (noinline small x) + lazy x
magic2 x = oneShot (\y -> y + x) (case x of { 0 -> 1; n -> n })

small :: Int -> Int
small x = x * 2

magic3 :: Int -> (# State# RealWorld, Int #)
magic3 n = runRW# (\s -> case newByteArray# 8# s of (# s1, a #) -> case writeIntArray# a 0# 5# s1 of { s2 -> case readIntArray# a 0# s2 of (# s3, i #) -> (# s3, I# i + n #) })

magic4 :: Bool -> Int
magic4 b = case runRW# (if b then \s -> (# s, 1 #) else \s -> (# s, 2 #)) of (# _, i #) -> i + 1

magic5 :: Int -> Int
magic5 x = runRW# (\_ -> x)

magic6 :: a -> b -> b
magic6 a b = a `seq` (b `seq` (a `seq` b))

magic7 :: forall a. a -> Int -> a
magic7 a n = case n of { 0 -> seq (seq a ()) a; _ -> a }

magic8 :: Int -> Word
magic8 x = unsafeCoerce x + case unsafeEqualityProof @Int @Word of UnsafeRefl -> x

magic9 :: Bool -> Ordering -> Int
magic9 b o = I# (dataToTag# b +# dataToTag# o) + case tagToEnum# (dataToTag# o) :: Bool of { True -> 1; False -> 0 }

magic10 :: Int -> IO Int
magic10 x = IO (\s -> keepAlive# x s (\s1 -> (# s1, x #)))

magic11 :: Addr# -> Int
magic11 a = if isTrue# (eqAddr# a nullAddr#) then 0 else I# (ord# (indexCharOffAddr# "abc"# 1#))

magic12 :: Int -> Int -> Bool
magic12 x y = isTrue# (reallyUnsafePtrEquality# x y)

class Named (s :: Symbol) where { nameOf' :: Proxy# s -> String }
magic13 :: String
magic13 = withDict @(Named "x") @(Proxy# "x" -> String) (\_ -> "x") (nameOf' (proxy# :: Proxy# "x"))

magic14 :: Int -> Int
magic14 x = assert (x > 0) (considerAccessible `seq` x)

-- ---- Known constructors ----

data T a where
  TI :: Int -> T Int
  TB :: Bool -> T Bool
  TE :: Show b => b -> [b] -> T a
  TF :: (a ~ (b, c)) => b -> c -> T a

known1 :: Int
known1 = case TI 3 of { TI n -> n + 1; TE _ _ -> 0; TF _ _ -> 1 }

known2 :: T a -> a -> a
known2 (TI n) m = case TI m of { TI k -> n + k; TE _ xs -> length xs }
known2 (TB b) c = b && c
known2 (TE x xs) y = case TE x xs :: T Int of { TE a as -> length (show a) `seq` length as `seq` y; TI _ -> y }
known2 (TF b c) (d, e) = case Just (b, c) of { Just (_, z) -> (d, z); Nothing -> (d, e) }

known3 :: Refl' a b -> a -> b
known3 r x = case r of { Refl' -> case Refl' of { (Refl' :: Refl' b b) -> x } }
data Refl' a b where { Refl' :: Refl' a a }

known4 :: a :~: b -> b :~~: c -> a -> c
known4 Refl HRefl x = x

newtype Wrap a = Wrap { unwrap :: a }
newtype Fn a = Fn { runFn :: a -> Wrap a }

known5 :: Fn Int
known5 = Fn (\x -> Wrap (x + 1))

known6 :: Int -> Int
known6 x = unwrap (runFn (Fn (\y -> case Wrap y of Wrap z -> Wrap (z + x))) x)

known7 :: Int -> Int
known7 x = case (# x, 'c' #) of (# a, c #) -> case (# | (# a, c #) #) :: (# Int | (# Int, Char #) #) of { (# n | #) -> n; (# | (# n, _ #) #) -> n + 1 }

data family DF a
data instance DF Int = DI Int | DJ
newtype instance DF Bool = DB Bool
data instance DF [a] where { DL :: a -> DF [a] }

known8 :: DF Int -> DF Bool -> DF [Int] -> Int
known8 a (DB b) (DL c) = case a of { DI n -> n + c; DJ -> if b then c else case DI 4 of { DI k -> k; DJ -> 0 } }

type family TF a where { TF Int = Maybe Int; TF Bool = Bool }
known9 :: TF Int -> TF Bool -> Int
known9 m b = case m of { Just n | b -> n; _ -> 0 }

data Strict = Strict !Int {-# UNPACK #-} !Int {-# UNPACK #-} !(Int, Bool) !(Wrap Int)
known10 :: Strict -> Int -> Int
known10 (Strict a b (c, d) e) x = case Strict (a + b) c (c, d) e of Strict p q (r, _) (Wrap s) -> p + q + r + s + x

data Rec = Rec { r1 :: Int, r2 :: !Bool, r3 :: forall a. a -> a } | Rec2 { r1 :: Int }
known11 :: Rec -> Rec
known11 r = r { r1 = r1 r + 1 }
known12 :: Rec -> Int
known12 Rec {..} = r3 r1
known12 r = r1 r

pattern Two :: a -> b -> (a, b)
pattern Two x y = (x, y)
pattern Head :: a -> [a]
pattern Head x <- x : _
pattern Even :: Int
pattern Even <- (even -> True) where { Even = 0 }
known13 :: [(Int, Int)] -> Int
known13 = \case { Head (Two Even y) -> y; Head (Two x _) -> x; _ -> Even }

-- ---- Join points and case of case ----

join1 :: Bool -> Bool -> Int -> Int
join1 a b x = case (if a then b else not b) of { True -> let y = x * x in y + y; False -> let z = x - 1 in z * z * z }

join2 :: Int -> Int -> Int
join2 n k = go n 0 where { go 0 acc = acc + k; go m acc = if even m then go (m - 1) (acc + m) else go (m - 2) acc }

join3 :: Int -> Int
join3 n = let { ev 0 = 1; ev m = od (m - 1); od 0 = 2; od m = ev (m - 1) } in ev n

join4 :: Maybe a -> (a -> Int) -> Int
join4 m f = let j x = f x + 1; k = 0 in case m of { Just y -> j y; Nothing -> k }

join5 :: Int -> Int
join5 x = 1 + (let loop y = if y > 100 then y else loop (y * 2 + x) in loop x)

join6 :: Either Int Bool -> Maybe Int -> (Int, Bool)
join6 e m = case (case e of { Left n -> (n, True); Right b -> case m of { Just k -> (k, b); Nothing -> (0, not b) } }) of (p, q) -> (p * p + p, q && not q)

join7 :: Int -> Int
join7 x = case (case x of { 0 -> LT; 1 -> EQ; _ -> GT }) of { LT -> small x; EQ -> 5; GT -> case compare x 7 of { LT -> 1; _ -> small (x + 1) } }

join8 :: forall a. Show a => Bool -> a -> String
join8 b x = let f :: forall c. c -> (c -> String) -> String
                f c g = g c ++ show x
            in if b then f x show else f 'c' (\_ -> "k")

join9 :: Int -> (Int -> Int) -> Int
join9 x f = f (case x of { 0 -> 1; _ -> f (case x of { 2 -> 3; n -> n }) }) + strictly (case x of { 5 -> 6; n -> n + 1 })
strictly :: Int -> Int
strictly !x = x

join10 :: Int -> Int#
join10 x = case x of { I# i -> let !j = case i of { 0# -> 5#; 1# -> 6#; k -> k *# 2# } in j +# j }

join11 :: Bool -> (Int -> Int) -> Int -> Int
join11 b f = case b of { True -> \x -> f x; False -> \x -> f (f x) }

-- ---- Arity, eta expansion and bottoms ----

arity1 :: Int -> Int -> Int
arity1 = \x -> let y = x + 1 in \z -> y + z
arity2 :: Int -> Int -> Int
arity2 x = small . (+ x)
arity3 :: Int -> a
arity3 x = error ("no " ++ show x)
arity4 :: HasCallStack => Bool -> Int -> Int
arity4 b = if b then error "bad" else \x -> x + length (getCallStack callStack)
arity5 :: Fn Int
arity5 = coerce (\(x :: Int) -> x)
arity6 :: Int -> ST s Int
arity6 x = ST (\s -> (# s, x #))
arity7 :: Int
arity7 = runST (arity6 3)
arity8 :: (Int -> Int) -> Int
arity8 f = let g = \x -> f x; h = g; k = \(x :: Int) (y :: Int) -> h x in k 1 2 + h 3 + map g [1] !! 0
arity9 :: Int -> Int -> Int
arity9 x = case x of { 0 -> undefined; _ -> \y -> x + y }
arity10 :: (?p :: Int) => Int -> Int
arity10 x = let ?p = ?p + x in inner where { inner = ?p * 2 }
arity11 :: IO ()
arity11 = let act = putStr "a" in act >> act
arity12 :: forall a. (forall b. b -> b) -> a -> a
arity12 f = f f

-- ---- Pragmas ----

inl1 :: Int -> Int -> Int
inl1 x y = x + y + x
{-# INLINE inl1 #-}
inl2 :: Int -> Int -> Int
inl2 x = \y -> inl1 y x
{-# INLINE inl2 #-}
inl3 :: Int -> Int
inl3 x = if x == 0 then 0 else inl3 (x - 1)
{-# INLINE inl3 #-}
inl4, inl5, inl6, inl7 :: [Int] -> Int
inl4 xs = foldr (+) 0 xs
{-# INLINABLE inl4 #-}
inl5 xs = inl4 (map (inl1 1) xs)
{-# NOINLINE inl5 #-}
inl6 xs = inl5 xs + inl2 1 2
{-# INLINE [~2] inl6 #-}
inl7 xs = inl6 xs
{-# OPAQUE inl7 #-}
inl8 :: Int -> (Int, Int)
inl8 x = (x, x)
{-# INLINE CONLIKE [1] inl8 #-}
inl9 :: (Show a, Num a) => a -> String
inl9 x = show (x + 1)
{-# SPECIALISE inl9 :: Int -> String #-}
{-# SPECIALISE INLINE inl9 :: Double -> String #-}
{-# INLINABLE inl9 #-}
inl10 :: Int -> Int
inl10 x = go x where { go 0 = 0; go n = go (n - 1); {-# INLINE go #-} }

{-# RULES
"small/small" forall x. small (small x) = small x
"inl4/nil"    inl4 [] = 0
"length/inl"  forall x. length (inl9 x) = 0
"zero"        arity7 = known1
  #-}

prof1 :: Int -> Int
prof1 x = prof2 x + prof3 x
{-# SCC prof1 #-}
prof2 = \x -> x + 1 :: Int
{-# SCC prof2 #-}
prof3 = (+) 1 :: Int -> Int
{-# SCC prof3 "third" #-}
prof4 = Just 'x'
{-# SCC prof4 #-}
prof5 = prof2
{-# SCC prof5 #-}

class Def a where
  def1 :: a -> Int
  def1 _ = 7
  def2, def3 :: a -> String
  default def2 :: Show a => a -> String
  def2 = show
  def3 x = def2 x ++ def2 x
  {-# INLINE def3 #-}
  {-# MINIMAL #-}
instance Def Int where { def1 x = x; {-# INLINE def1 #-} }
instance Def Bool
instance (Def a, Show a) => Def [a] where { def3 = concatMap def3 }
class Single a where { single :: a -> Int }
instance Single Int where single = small
instance Single a => Single (Maybe a) where { single = maybe 0 single; {-# NOINLINE single #-} }
class (Single a, Def a) => Both a where { both :: a -> Int; both x = single x + def1 x }
instance Both Int
useBoth :: Int
useBoth = both (3 :: Int) + def1 (4 :: Int) + single (Just (5 :: Int)) + length (def3 True)

-- ---- Strings and literals ----

str1, str2, str3 :: String
str1 = "ab" ++ ("cd" ++ str2)
str2 = foldr (:) "tail" "head"
str3 = build (\c n -> foldr c n "xy") ++ ""
str4 :: String -> Int
str4 "abc" = 1
str4 "" = 2
str4 ('a' : 'b' : _) = 3
str4 _ = 4
str5 :: (Eq a, IsString a) => a -> Bool
str5 x = x == fromString "over"
lit1 :: Integer -> Int
lit1 0 = 0
lit1 123456789012345678901234567890 = 1
lit1 (-5) = 2
lit1 _ = 3
lit2 :: Double -> Char -> Word -> Int
lit2 1.5 'x' 7 = 0
lit2 (-0.0) c (w :: Word) | c > 'a' = 1 | w < 3 = 2
lit2 _ _ _ = 3
lit3 :: Int -> Int
lit3 (n + 3) = n
lit3 n = -n
lit4 :: Int# -> Int#
lit4 3# = 4#
lit4 x = x +# 0# +# (2# *# 3#)
lit5 :: Bool
lit5 = isTrue# (3# ># 4#) || isTrue# (3.0## ==## 3.0##) || (2 :: Integer) ^ (3 :: Int) == 8

-- ---- Unlifted things ----

type Un :: UnliftedType
data Un = Un Int | Um
un1 :: Un -> Int
un1 u = case u of { Un x -> let v = Un x in un2 v v; Um -> 0 }
un2 :: Un -> Un -> Int
un2 (Un a) _ = a
un2 _ (Un b) = b
un2 _ _ = 1
newtype N# = N# Int#
un3 :: N# -> N# -> Int
un3 (N# a) (N# b) = I# (a +# b)
un4 :: Int -> Int
un4 x = let !(I# i) = x; !j = i *# i; !(# a, b #) = quotRemInt# j 3# in I# (a +# b)
un5 :: (# Int, Bool #) -> (# Int | Bool #)
un5 (# a, b #) = if b then (# a | #) else (# | b #)
un6 :: forall (r :: RuntimeRep) (a :: TYPE r). (Int -> a) -> a
un6 f = f 3
un7 :: Int
un7 = I# (un6 (\(I# x) -> x))

-- ---- Matching ----

data Void'
deriving instance Show Void'
absurd' :: Void' -> a
absurd' v = case v of {}
data Color = Red | Green | Blue | Grey Int deriving (Eq, Ord, Show, Read)
col1 :: Color -> Int
col1 = \case { Red -> 1; c | c == Green -> 2 | Grey n <- c -> n; _ -> 3 }
col2 :: Color -> Color
col2 c = case c of { Red -> Red; Green -> Green; Blue -> Blue; Grey n -> Grey n }
col3 :: Color -> Bool
col3 c = case c of { Red -> case c of { Red -> True; _ -> False }; _ -> case c of { Red -> False; Green -> True; _ -> case c of { Green -> False; Blue -> True; Grey _ -> False } } }
col4 :: (Int, Int) -> (Int, Int)
col4 p = case p of (a, b) -> (a, b)
col5 :: Bool -> Bool
col5 b = case b of { True -> True; False -> False }
col6 :: Maybe Int -> Int
col6 ~(Just x) = x
col7 :: [Int] -> Int
col7 xs = let (a, b) = span even xs; [c, d] = a in c + d + length b
col8 :: Int -> String
col8 x = if | x > 3, y <- x * 2 -> show y | otherwise -> "no"
col9 :: Int -> Int
col9 x = let !y = small x in case y of { !z -> case z of { 0 -> z + y; w -> w + z } }

-- ---- Types ----

lin1 :: a %1 -> (a -> b) -> (a %1 -> b) -> b
lin1 x _ g = g x
lin2 :: (a, b) %1 -> (b, a)
lin2 (x, y) = (y, x)
data Lin a where { Lin :: a %1 -> Int -> Lin a }
lin3 :: Lin a %1 -> Lin a
lin3 (Lin a n) = Lin a n

data Some (c :: Type -> Constraint) = forall a. c a => Some a
some1 :: [Some Show] -> [String]
some1 xs = [show a | Some a <- xs]
some2 :: Some Show
some2 = Some (3 :: Int)
some3 :: forall a. Typeable a => a -> String
some3 _ = show (typeRep (Proxy :: Proxy (Maybe a)))

newtype Age = Age Int deriving newtype (Eq, Ord, Num, Show)
newtype App f a = App (f a) deriving stock (Functor, Foldable, Traversable)
newtype Rose a = Rose (a, [Rose a]) deriving stock (Eq, Show)
via1 :: Age -> Age -> [Age]
via1 a b = coerce [a + b, 3]
via2 :: (forall a. Eq a => Eq (f a)) => App f Int -> App f Int -> Bool
via2 (App a) (App b) = a == b

poly1 :: Int -> ([Int], String)
poly1 n = let { twice f x = f (f x); pair = (twice (n :) [], twice ('c' :) "") } in pair
poly2 :: (Eq b, Num b) => b -> Int
poly2 y = let go z = if z == 0 then 0 else 1 + go (z - 1) in go y
poly3 = let (f, g) = (\x -> x, \y -> y) in (f 'c', g True)
poly4 x = (x, x)
poly5 = poly4

unsafe1 :: Int
unsafe1 = unsafePerformIO (return 3)
{-# NOINLINE unsafe1 #-}

unused1 :: Int -> Int
unused1 x = let { _a = x + 1; _b = undefined :: Int; c = _a } in x

-- ---- Forms that few programs have ----

str6, str7, str8, str9 :: String
str6 = unpackAppendCString# "ab"# (unpackAppendCString# "cd"# "x")
str7 = unpackFoldrCString# "ab"# (:) (unpackFoldrCString# "cd"# (:) str6)
str13, str14 :: (Char -> String -> String) -> String
str13 f = unpackFoldrCString# "ab"# f (unpackFoldrCString# "cd"# f "e")
str14 f = let g = \c d -> f c (c : d) in unpackFoldrCString# "ab"# g (unpackFoldrCString# "cd"# g (unpackFoldrCString# "fg"# (\x y -> f x (x : y)) "e"))
str8 = case unpackCString# "abc"# of { c : cs -> cs ++ [c]; [] -> "none" }
str9 = case unpackCStringUtf8# "\195\169\226\130\172\240\159\152\128\192\128z"# of { a : b : c : cs -> c : b : a : cs; cs -> cs }
str10 :: String -> Int
str10 s = case (unpackCString# ""#, unpackCStringUtf8# "\226\130\172"#) of { ([], _ : t) -> length t + length s; (_, _) -> 0 }
str11 :: Int
str11 = I# (cstringLength# "four"#) + (if eqString (unpackCString# "a"#) (unpackCString# "a"#) then 1 else 2)
str12 :: Bool
str12 = eqString (unpackCString# "a"#) (unpackCString# "b"#) || eqString (unpackCString# "c"#) "c"

beta1 :: Int# -> Int#
beta1 y = (\x -> x +# x) (case y of { 0# -> 1#; 5# -> 7#; _ -> 2# })
beta2 :: Bool -> Int# -> Int
beta2 b y = I# ((\x -> case y of { 1# -> x; _ -> x *# x -# x }) (if b then y else 3#))
beta3 :: Bool -> Int -> Int
beta3 b x = (\y -> strictly y + y) (if b then x else 3)
beta4 :: Bool -> (Int -> Int) -> Int
beta4 b f = f (case (if b then Just 3 else Nothing) of { Just n -> strictly (f n); Nothing -> f 2 })
beta5 :: Bool -> Bool -> Int -> Int
beta5 a b x = strictly (strictly (if a then (if b then x else x * 3 + 2) else x + x + x * 7))

cast1 :: Int -> Age
cast1 = case (coerce :: (Int -> Int) -> (Int -> Age)) of { k -> k (\x -> x + 1) }
cast2 :: Int
cast2 = case (coerce (\(x :: Int) (y :: Age) -> x) :: Age -> Int -> Int) of { k -> k 3 4 }
cast3 :: (a :~: Int) -> a -> a
cast3 r x = case r of { Refl -> (\y -> y + 1) x }
cast4 :: forall f a. (f :~: Maybe) -> f Int -> Int
cast4 r x = case r of { Refl -> case x of { Just n -> n; Nothing -> 0 } }
cast5 :: ((a, b) :~: (Int, c)) -> a -> b -> c -> Int
cast5 Refl a b c = case [b, c] of { _ : _ -> a; [] -> 0 }
cast6 :: (forall x. f x :~: g x) -> f Int -> g Int
cast6 r x = case r @Int of { Refl -> x }
cast7 :: ((a -> b) :~: (c -> d)) -> (a -> b) -> c -> d
cast7 Refl f = \x -> f x
cast8 :: (Int ~ a) => Maybe a -> a
cast8 = \case { Just x -> x + 1; Nothing -> 0 }
cast9 :: (a :~: b) -> (b :~: c) -> (c :~: a) -> a -> (a, b, c)
cast9 Refl Refl Refl x = (x, x, x)
data Eql a b where { Eql :: (a ~ b) => Eql a b }
cast10 :: Eql (Maybe a) (Maybe b) -> Eql b a
cast10 Eql = Eql
data Box' a = Box' (a :~: Int) a
cast11 :: Box' a -> a
cast11 (Box' Refl a) = case Box' Refl a of { Box' r b -> case r of { Refl -> b + a } }
newtype Fix f = Fix (f (Fix f))
cast12 :: Fix Maybe -> Int
cast12 (Fix m) = case m of { Nothing -> 0; Just k -> 1 + cast12 k }
type family Loop1 a where { Loop1 [a] = Loop1 a; Loop1 a = a }
cast13 :: Loop1 [[Int]] -> Int
cast13 x = x + 1
cast14 :: (Loop1 a ~ Bool) => a -> Loop1 a -> Bool
cast14 _ b = not b

over :: Int -> Int -> Int
over a b = a - b
{-# NOINLINE over #-}
lams :: (Int -> Int -> Int) -> Int
lams f = f 1 2
{-# NOINLINE lams #-}

-- ---- Values that are looked at in several ways ----

elim1 :: Bool -> Bool -> Bool
elim1 a b = case a of { True -> case b of { True -> a; False -> b }; False -> case a of { False -> b; True -> False } }
elim2 :: Int -> Int -> Int
elim2 x y = case x of { 1 -> case y of { 1 -> x; _ -> x + y }; 2 -> x; z -> case z of { 1 -> 100; 2 -> 200; 3 -> x; w -> w } }
elim3 :: Maybe Color -> Color
elim3 m = case m of { Just c@(Grey _) -> c; Just Red -> Red; Just c -> case c of { Grey n -> Grey (n + 1); Red -> Blue; d -> d }; Nothing -> Red }
elim4 :: a -> (a, a) -> a
elim4 x p = case p of { (a, b) -> case p of { (c, d) -> case x `seq` a of { y -> d } } }
elim5 :: Int -> Int
elim5 x = case x + 1 of { y -> case y of { !z -> case small z of { _ -> z } } }
elim6 :: Char -> Int
elim6 c = case c of { 'a' -> 1; 'b' -> case c of { 'a' -> 2; _ -> 3 }; _ | c == 'a' -> 4 | otherwise -> case c of { C# '\0'# -> 5; C# d -> I# (ord# d) } }
elim7 :: Word# -> Word#
elim7 w = case w of { 0## -> 1##; 1## -> case w of { 1## -> 2##; _ -> 3## }; v -> v `plusWord#` w }
elim8 :: () -> Int
elim8 u = case u of { () -> case u of { () -> 3 } }
elim9 :: Either a b -> Either a c -> Int
elim9 (Left _) (Left _) = 1
elim9 (Right _) (Left _) = 2
elim9 (Left _) (Right _) = 3
elim9 _ _ = 4

many :: Int -> Int -> Int -> Int -> Int
many a b c d = f1 a (f2 b (f3 c)) + f3 (f1 d (let { y = f2 a b; z = y + y } in z * y)) where { f1 p q = p + q * a; f2 p q = f1 q p + b; f3 = f2 3 . f1 4 }

deep :: Int -> [Int]
deep n = [x * y | x <- [1 .. n], odd x, let y = x + n, y > 3, z <- [x .. y], z /= 4] ++ [case v of { (a, b) | a > b, let c = a - b -> c | otherwise -> b } | v <- zip [1 ..] [n, n - 1 .. 0]]

io1 :: Int -> IO Int
io1 n = do { let { m = n + 1 }; putStr (show m); xs <- mapM (\x -> do { print x; pure (x + m) }) [1 .. m]; if null xs then io1 (n - 1) else pure (sum xs) }

prim1 :: Int# -> Int# -> Int
prim1 a b = I# (a +# b)
{-# NOINLINE prim1 #-}
dup1 :: Bool -> Int# -> Int
dup1 b y = prim1 (case y of { 0# -> 1#; 5# -> 7#; _ -> 2# }) (case b of { True -> y; False -> 3# })
dup2 :: Bool -> Int# -> (Int, Int)
dup2 b y = case prim1 (case b of { True -> y; False -> 3# }) of { f -> (f 3#, f (case y of { 0# -> 1#; _ -> y +# y })) }
dup3 :: Bool -> Int -> Int
dup3 b x = case (case b of { True -> prim1 3#; False -> \y -> I# y }) (case x of { I# 0# -> 1#; I# z -> z *# z }) of { 0 -> 1; n -> n + x }

inl11 :: Int -> Age
inl11 = coerce (\(x :: Int) -> x + length (show x) + small x + length (show (x + 1)) + length (show (small x)))
{-# INLINABLE inl11 #-}
inl12 :: Int -> Age
inl12 = coerce (\(x :: Int) -> x + length (show x))
{-# INLINE inl12 #-}
inl13, inl14 :: Int -> Wrap Int
inl13 = coerce (\(x :: Int) -> x + length (show x))
inl14 = coerce (\(x :: Int) -> x + length (show x) + 1)
{-# NOINLINE inl14 #-}

prof6 :: Int -> (Int, Int)
prof6 = \x -> let y = x + 1 in (y, y)
{-# SCC prof6 #-}
prof7 = let z = small 3 in Just (z, z)
{-# SCC prof7 #-}
prof8 :: Age -> Wrap Int
prof8 = coerce (\(x :: Int) -> x * small x)
{-# SCC prof8 #-}
prof9 = (small, small 3)
{-# SCC prof9 #-}
prof10 = let g y = if y > (9 :: Int) then y else g (y * 2) in g
{-# SCC prof10 #-}
useProfs :: (Int, Maybe (Int, Int))
useProfs = (prof1 (snd (prof6 (prof10 4))) + fst prof9 (snd prof9), prof7)
