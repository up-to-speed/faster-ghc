{-# LANGUAGE TemplateHaskell, LambdaCase, MultiWayIf, TupleSections, UnboxedTuples, UnboxedSums, MagicHash, ViewPatterns, BangPatterns, RecordWildCards, NamedFieldPuns,
  ParallelListComp, RecursiveDo, ImplicitParams, TypeApplications, ScopedTypeVariables, OverloadedLabels, OverloadedRecordDot, NegativeLiterals, PatternSynonyms, Arrows,
  QualifiedDo, DataKinds, KindSignatures, RankNTypes, TypeOperators #-}
module Quotes where

import Language.Haskell.TH
import Data.Char (ord)
import qualified Data.List as L

data R = R { fa :: Int, fb :: Bool } | S Int

pattern P :: a -> b -> (a, b)
pattern P x y = (x, y)

e1 :: Q Exp
e1 = [| \x -> x + 1 |]

e2, e3, e4, e5, e6, e7, e8, e9 :: Q Exp
e2 = [| let f 0 = "zero"; f n | n > 3, Just m <- lookup n [(4, "x")] = m | otherwise = show (n :: Int) where { k = 'c'; g !z = z } in (f 3, f, L.sort [ord 'a' ..]) |]
e3 = [| do { x <- getLine; let { y = x ++ "a" }; print y; pure (x, y) } |]
e4 = [| [ (a, b) | a <- [1, 3 .. 9 :: Int], b <- "ab", let { c = a }, odd c ] |]
e5 = [| \case { Just x | x -> 1; _ -> (-2) :: Int } |]
e6 = [| if | True -> 'x' | Just y <- Just 'z', False -> y |]
e7 = [| (,3) |]
e8 = [| R { fa = 1, fb = False } |]
e9 = [| \r -> r { fa = 2 } |]

f1 :: Q Exp -> Q Exp
f1 z = [| \x -> ($z, x, $(f1 [| x |])) |]

f2 :: Int -> Q Exp
f2 n = [| n + fa (S n) |]

f3 :: Q Exp
f3 = [| [ (x, y) | x <- [1 :: Int ..] | y <- "abc" ] |]

f4 :: Q Exp
f4 = [| (1.5 :: Double, 1e200 :: Double, 3#, 'x'#, "hi"#, 2.5##, 3##, 1.0#, "str", 'c', -1) |]

f5 :: Quote m => m Exp
f5 = [| let (x, Just y) = (1, Just 2) :: (Int, Maybe Int); z :: forall a. a -> a; z = id; infixl 5 `z` in x + y |]

f6 :: Q Exp
f6 = [| (read @Int "3", (+ 1), (1 +), (`div` 2), - 5, not . not $ True, L.nub) |]

p1, p2, p3 :: Q Pat
p1 = [p| (x, Just y, _, 'c', 3, -4, "s", [a, b], !c, ~d, z@(R { fa = 7 }), P 1 2) |]
p2 = [p| (subtract 1 -> n) |]
p3 = [p| (x :: Maybe Int) : xs |]

v1, v2 :: Name
v1 = 'map
v2 = ''Maybe

t1, t2, t3 :: Q Type
t1 = [t| forall a b. (Show a, Eq b) => a -> Maybe b -> [(a, b)] -> (# Int, Char #) |]
t2 = [t| 'Just '[Int, Char] |]
t3 = [t| Either Int $t1 |]

typed :: Code Q Int
typed = [|| 1 + $$typed2 ||]

typed2 :: Code Q Int
typed2 = [|| length "abc" ||]
