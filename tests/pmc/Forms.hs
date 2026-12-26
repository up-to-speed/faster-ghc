{-# LANGUAGE BangPatterns, EmptyCase, GHC2021, LambdaCase, MultiWayIf, NPlusKPatterns, OverloadedLists, ParallelListComp, UnboxedSums, UnboxedTuples, ViewPatterns #-}
-- | Every place in a program that the pattern-match checker looks at, with clauses that nothing reaches and values that no clause takes.
module Forms where

import Data.List (sortBy, uncons)
import GHC.Exts (IsList (..), considerAccessible)

data Colour = Red | Green | Blue | Grey Int
  deriving (Eq, Show)

data Shape = Circle { radius :: Double } | Square { side :: Double, colour :: Colour } | Point

newtype Wrap a = Wrap { unwrap :: Maybe a }

-- ---- Functions ----

missing :: Colour -> Int
missing Red = 1
missing (Grey 3) = 2

redundant :: Colour -> Colour -> Int
redundant Red _ = 1
redundant _ Red = 2
redundant Red Red = 3
redundant (Grey _) _ = 4
redundant _ (Grey n) = n
redundant Green Green = 5
redundant Green Blue = 6
redundant Blue _ = 7
redundant _ _ = 8

wrapped :: Wrap Colour -> Wrap Bool -> Int
wrapped (Wrap (Just Red)) _ = 1
wrapped (Wrap Nothing) (Wrap (Just True)) = 2
wrapped _ (Wrap Nothing) = 3

lists :: [Int] -> [[Bool]] -> Int
lists [] _ = 0
lists [_] ([] : _) = 1
lists (x : _ : []) [[True], _] = x
lists (_ : _ : _ : _) (_ : [False] : _) = 2

tuples :: (Bool, (Colour, ())) -> (# Int, Bool #) -> (# Int | Bool #) -> Int
tuples (True, (Red, ())) (# _, True #) (# 1 | #) = 1
tuples (False, _) (# n, False #) (# | True #) = n

fields :: Shape -> Double
fields Circle { radius = r } = r
fields Square { colour = Red, side = s } = s
fields Square { colour = Grey n } = fromIntegral n

plus :: Int -> Int
plus 0 = 0
plus (n + 3) = n

-- ---- Bangs, laziness, aliases ----

bangs :: Maybe Int -> Bool -> Int
bangs !(Just n) !True = n
bangs !_ !False = 1
bangs !x _ = maybe 0 id x

twice :: Bool -> Int
twice !x = case x of { !True -> 1; !False -> 2 }

lazy :: (Bool, Colour) -> Bool -> Int
lazy ~(True, c) True = if c == Red then 1 else 2
lazy all_@(b, Green) x@False = if b == x then 3 else length (show all_)

inaccessible :: () -> Bool -> Int
inaccessible _ True = 1
inaccessible () True = 2
inaccessible _ _ = 3

-- ---- Guards and local bindings ----

guards :: Int -> Maybe Colour -> Int
guards n c
  | n > 3 = 1
  | n > 3, Just Red <- c = 2
  | Just Green <- c = 3
  | Just d <- c, Green <- d = 4
  | let e = c, Nothing <- e = 5
  | True <- n < 0 = 6

always :: Bool -> Int
always b
  | b = 1
  | otherwise = 2
  | not b = 3

known :: Maybe Int -> Maybe Int -> Int
known x y
  | same, Just n <- z = n
  | Nothing <- x, Just _ <- z = 0
  | Just n <- w = n
  where
    z = x
    w = Just 5
    same = True

accessible :: Bool -> Int
accessible True = 1
accessible False = 2
accessible _ | considerAccessible = 3

views :: [Int] -> Int
views (uncons -> Just (x, _)) = x
views (uncons -> Just (_, [])) = 1
views (length -> 0) = 2

-- ---- What is known further in ----

further :: Colour -> Maybe Colour -> Int
further Red _ = 0
further c (Just d) = case c of
  Red -> 1
  Green -> case d of { Green -> 2; Blue -> 3 }
  Blue | Green <- c -> 4
       | Red <- d -> case d of { Red -> 5; Grey _ -> 6 }
  Grey n -> n
further c Nothing = case (c, Red) of
  (Red, _) -> 7
  (Green, Red) -> 8
  (Grey _, _) -> 9

inWhere :: Maybe Colour -> Int
inWhere (Just Red) = 1
inWhere c = helper
  where
    helper = case c of { Just Red -> 2; Just Green -> 3; Nothing -> 4 }

-- ---- Expressions ----

lambda :: [Maybe Int] -> [Int]
lambda = map (\(Just n) -> n)

lambdaCase :: Colour -> Int
lambdaCase = \case { Red -> 1; Green -> 2; Red -> 3 }

lambdaCases :: Colour -> Bool -> Int
lambdaCases = \cases
  Red True -> 1
  _ False -> 2
  Green False -> 3

multiway :: Int -> Int
multiway n = if | n > 3 -> 1
                | n < 0, even n -> 2

emptyCase :: Colour -> Int
emptyCase c = case c of {}

emptyFunction :: Bool -> Int
emptyFunction = \case {}

binding :: Maybe Int -> (Bool, [Int]) -> Int
binding m p = n + length ys
  where
    Just n = m
    (True, y : ys) = p
    !(Just _) = m

statements :: [Maybe Int] -> Maybe Int -> IO [Int]
statements xs m = do
  Just k <- pure m
  let Just j = m
  (a, b) <- pure (k, j)
  mapM_ (\Nothing -> pure ()) xs
  pure [n + a + b | Just n <- xs, let { Just o = m }, o > 3 | True <- [True, False]]

updates :: Shape -> Shape
updates s = (s { side = 3, colour = Blue }) { radius = 1 }

sorted :: [Colour] -> [Colour]
sorted = sortBy (\a b -> case (a, b) of { (Red, Red) -> EQ; (Red, _) -> LT; (_, Red) -> GT })

overloaded :: [Int] -> Int
overloaded [1, 2] = 1
overloaded [_] = 2
overloaded xs | [] <- xs = 3
