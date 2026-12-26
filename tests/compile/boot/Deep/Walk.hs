{-# LANGUAGE TypeFamilies #-}
module Deep.Walk (walk, total, seen, module Deep.Last) where

import {-# SOURCE #-} Node
import Deep.Last

walk :: Show a => Node a -> String
walk n = show (size n) ++ take 3 (show n) ++ show (height (fmap (const ()) n))

total :: Colour -> Int
total Red = 0
total Green { depth = d, shade } = if shade then d else negate d
total (Other x) = length (show x)

seen :: Shape s => Maybe s -> String
seen Nothing = "none"
seen (Just s) = replicate (corners s [s, s]) (if s == s then 'x' else 'y')

pair :: a -> Pair a
pair x = (x, Wrap (Just x))

next :: Next (Maybe Int) -> Next Bool
next = not

both :: Sum Int Int -> Int
both (a :+ b) = a + b + last_ start
