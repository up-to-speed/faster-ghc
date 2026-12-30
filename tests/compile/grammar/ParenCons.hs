-- Parentheses on the left of an equation: around constructors before their arguments, and around functions with some of theirs
module ParenCons where

import Data.List.NonEmpty (NonEmpty (..))

sums :: Int -> Int
sums x = a + b + c
  where
  (,,) a b c = (x, x + 1, x + 2)

both :: Int -> Int
both y = let (,) p q = (y, y) in p + q

(,) top bottom = (1 :: Int, 2 :: Int)

(:) first rest = "word"

(:|) one more = 'x' :| "yz"

() = ()

[] = ""

(plus x) y = x + y + 1 :: Int

(a <+> b) c = a * b * c :: Int

((twice x)) y = x + y * 2 :: Int

(((all3 x) y)) z = x + y + z :: Int

((named)) x = x + 1 :: Int

((a <-> b)) c = a - b - c :: Int

pick :: Int
pick = case (1, 2, 3) of (,,) i j k -> i + j + k
