{-# LANGUAGE GHC2021, BlockArguments, ImplicitParams, LambdaCase, MultiWayIf, NPlusKPatterns, OverloadedRecordDot, ParallelListComp, PatternSynonyms #-}
{-# LANGUAGE RecordWildCards, RecursiveDo, TransformListComp, TypeFamilies, UnboxedSums, UnboxedTuples, ViewPatterns, MagicHash, DefaultSignatures, DerivingStrategies, StaticPointers #-}
-- | Expressions, patterns and bindings that the desugarer treats in ways of their own. Never run, only compiled.
module Shapes where

import Control.Monad.Fix (MonadFix)
import Data.List (sortOn)
import Data.Ratio (Ratio)
import GHC.Exts (Int (..), Int#, groupWith, sortWith, the, (+#))
import GHC.StaticPtr (StaticPtr)

-- Lists
pairs :: [Int] -> [Char] -> [(Int, Char)]
pairs xs ys = [(x + z, y) | x <- xs, x > 1, let z = x * 2, y <- ys, (_, 'a') <- [(z, y)]]

zipped :: [a] -> [b] -> [c] -> [(a, b, c)]
zipped as bs cs = [(a, b, c) | a <- as, _ <- [()] | b <- bs | c <- cs]

grouped :: [(String, Int)] -> [(String, Int, Int)]
grouped rows = [(the name, sum n, length n) | (name, n) <- rows, then group by name using groupWith, then sortWith by sum n, then take 5, then reverse]

ranges :: (Int, Double, Char, Integer) -> ([Int], [Int], [Double], String, [Integer])
ranges (i, d, c, n) = ([i ..], [i, 3 .. 9], [d, 1.5 .. 2], ['a' .. c], [n, n - 1 ..])

long :: [Int]
long = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40]

-- Patterns
data Shape a = Circle { radius :: !a, name :: String } | Square { side :: a, name :: String } | a :+: a | Empty
data Some where { Some :: Show a => { shown :: a, count :: Int } -> Some; None :: Some }
data Ex f = forall a. Ex (f a) (a -> Int)
newtype Wrap f a = Wrap { unwrap :: f a }

mixed :: Shape Int -> [Int] -> Maybe Some -> Int
mixed (Circle 0 _) (1 : _) _ = 1
mixed Circle { name = "big", radius = r } (x : 2 : _) Nothing | r > x = r | Just y <- lookup r [(x, r)], y > 2 = y
mixed (Square s "small") [a, b, c] (Just None) = a + b + c + s
mixed (a :+: ((+ 1) -> b)) xs@(~(y : ys)) _ | null xs = a | otherwise = b + y + length ys
mixed s !_ (Just Some { shown = v, .. }) = length (show v) + count + length (name s)
mixed _ _ _ = -1

literals :: Integer -> Double -> Char -> String -> Ratio Int -> Int
literals 0 _ _ _ _ = 0
literals 123456789012345678901234567890 _ _ _ _ = 1
literals (-5) 1.5 _ _ _ = 2
literals (n + 3) (-0.25) 'x' _ _ = fromInteger n
literals _ 1e3 'y' "" 3 = 4
literals _ _ '\1234' "text" _ = 5
literals _ _ _ ('t' : _) 0.5 = 6
literals _ _ _ _ _ = 7

unboxed :: Int -> (# Int | Bool | (# #) #) -> (# Int, Int# #)
unboxed (I# i) = \case
  (# n | | #) -> (# n, i +# 1# #)
  (# | True | #) -> (# 0, i #)
  (# | _ | #) -> case i of { 3# -> (# 3, 4# #); -1# -> (# 1, 2# #); _ -> (# 2, i #) }
  (# | | (# #) #) -> (# I# i, 7# #)

ascribed :: forall a. Show a => a -> (forall b. b -> b) -> String
ascribed (x :: a) f = show (f x) ++ show @Int (f 3)

existential :: Ex f -> (forall a. f a -> a) -> Int
existential (Ex x g) h = g (h x)

pattern Pair :: a -> b -> (a, b)
pattern Pair x y <- (x, y) where Pair x y = (x, y)
pattern Point { px, py } = (px, py)
pattern Big :: (Ord a, Num a) => a
pattern Big <- ((> 100) -> True)
{-# COMPLETE Pair #-}

synonyms :: (Int, Int) -> Int
synonyms (Pair 1 y) = y
synonyms Point { px = 2, py = Big } = 2
synonyms p = px p + py p { px = 9 }

-- Choice
choices :: Int -> Int -> Int
choices x y = if | x > y, even x -> 1 | Just z <- pure y, z > 3 -> z | otherwise -> if x == 2 then 3 else 4

many :: Int -> Int -> Int
many = \cases { 1 _ -> 1; x y | x > y -> x | y > 5 -> 5; _ _ -> 0 }

fallsThrough :: Maybe Int -> Either Int Int -> Int
fallsThrough m e = case (m, e) of
  (Just n, Left k) | n > k -> 1 | n < k, k > 5 -> 2
  (Just _, Right 3) -> 3
  (Nothing, Left ((`div` 2) -> 4)) -> 4
  _ | m == Just 2 -> 5

-- Records
updated :: Shape Int -> Shape Bool
updated s = s { side = True, name = "new" }

update2 :: Some -> Some
update2 s = s { count = s.count + 1 }

wild :: Int -> String -> Shape Int
wild radius name = Circle { .. }

-- Operators
sections :: [Int -> Int]
sections = [(subtract 1), (+ 2), (3 -), (`div` 4), (5 `div`), negate . (* 2)]

-- Monads
actions :: IO (Int, Int)
actions = do
  line <- getLine
  let n = length line; m = n + 1
  Just k <- pure (Just n)
  (a, ~(b, _)) <- pure (k, (m, ()))
  print a
  rec { let { xs = 1 : ys }; ys <- pure (take 3 xs) }
  _ <- pure ys
  pure (a, b)

knot :: MonadFix m => m [Int]
knot = mdo { xs <- pure (1 : map (+ 1) ys); ys <- pure (take 4 xs); pure ys }

-- Bindings
local :: Int -> (Int, Bool)
local n = (even' n, odd' True) where
  even' 0 = 1
  even' k = if odd' (k - 1) then 2 else even' (k - 1)
  odd' x = pick [x] == [x]
  pick (y : _) = [y]
  pick [] = []

tuples :: (Int, (Bool, Char)) -> (Char, Bool)
tuples t = let { (a, (b, c)) = t; !d = a + 1; ~e@(_, f) = (d, c) } in seq e (f, b)

(top1, top2) | long == [] = (1 :: Int, 'a') | otherwise = (2, 'b')

implicit :: (?depth :: Int) => Int
implicit = let ?depth = ?depth + 1; in ?depth * 2

{-# INLINE [1] inlined #-}
{-# SPECIALISE general :: Int -> Int -> [Int] #-}
{-# SPECIALISE INLINE general :: Integer -> Int -> [Integer] #-}
{-# RULES "inlined/0" [~2] forall x. inlined x 0 = x; "general" forall (n :: Int). general n 0 = [] #-}
inlined :: Int -> Int -> Int
inlined x y = x + y
{-# NOINLINE inlined2 #-}
inlined2 :: Int -> Int
inlined2 = inlined 3
{-# OPAQUE opaque #-}
opaque :: Int -> Int
opaque = (* 2)
general :: Num a => a -> Int -> [a]
general x n = replicate n (x + 1)

class Container f where
  empty :: f a
  insert :: Ord a => a -> f a -> f a
  toL :: f a -> [a]
  default toL :: Foldable f => f a -> [a]
  toL = foldr (:) []
  {-# MINIMAL empty, insert #-}
instance Container [] where
  {-# SPECIALISE instance Container [] #-}
  empty = []
  {-# INLINE insert #-}
  insert x = sortOn id . (x :)
instance (Show a, Show b) => Show (a -> b) where { showsPrec d _ = showParen (d > 10) (showString "fun") }
deriving instance (Show a, Eq a) => Show (Shape a)
deriving newtype instance Show (f a) => Show (Wrap f a)
data Tree a = Leaf | Node (Tree a) a (Tree a) deriving (Eq, Ord, Show, Read, Functor, Foldable, Traversable)
data Day = Mon | Tue | Wed | Thu deriving (Eq, Ord, Enum, Bounded, Show, Read)

type family F a where { F Int = Bool; F a = a }
casts :: F Int -> F Bool -> Bool
casts x y = x && y

pointer :: StaticPtr (Int -> Int)
pointer = static (+ 1)
