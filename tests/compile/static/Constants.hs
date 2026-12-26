{-# LANGUAGE StaticPointers, ScopedTypeVariables, MagicHash #-}
-- Without a static form the extension still moves what is constant.
module Constants where

import GHC.Exts

constants :: Int -> [Int]
constants n = let big = [1, 2, 3, 4] in map (+ n) (reverse big)

count :: [a] -> Int -> Int
count xs k = go xs 0 + k
  where
    go :: [b] -> Int -> Int
    go [] n = n
    go (_ : r) n = go r (n + 1)

-- Two functions that call each other and need a type
empties :: forall a. a -> [Maybe a]
empties _ = even' (4 :: Int)
  where
    even', odd' :: Int -> [Maybe a]
    even' 0 = []
    even' n = Nothing : odd' (n - 1)
    odd' 0 = [Nothing]
    odd' n = even' (n - 1)

-- An expression that fails takes values as arguments.
check :: Int -> Int -> Int
check n k
  | n < 0 = error ("negative: " ++ show n)
  | otherwise = n + k

len :: String -> Int#
len s = case length s of I# k -> k
{-# NOINLINE len #-}

-- A constant without a box gets one.
heavy :: Int -> Int
heavy (I# n) = I# (n +# len "abcdef")

labelled :: Int -> Either String Int -> String
labelled n e = case e of
  Left s -> s ++ concat ["a", "b"]
  Right k | k > n -> unwords ["more", show k]
          | otherwise -> unwords (words "less or equal")

loop :: Int -> Int
loop n = go n 0
  where
    go 0 acc = acc
    go k acc = let step = length "step" in go (k - 1) (acc + step)
