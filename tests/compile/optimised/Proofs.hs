{-# LANGUAGE GADTs, TypeOperators #-}
{-# OPTIONS_GHC -O2 #-}
-- | Every call of `pair` passes a proof that its two types are the same. GHC makes one of all proofs for `Int`, but it keeps two for `Bool`: a map with one key counts
-- all coercions as the same, and so the first proof for `Bool` gets into a place where nobody finds it (GHC.Core.Map.Expr).
module Proofs (numbers, answers, more, others, either') where

pair :: (a ~ b, Show a) => a -> b -> String
pair x y = show x ++ show y
{-# OPAQUE pair #-}

numbers :: Int -> String
numbers n = pair n (n + 1)

answers :: Bool -> String
answers b = pair b (not b)

more :: Int -> String
more n = pair n (n * 2) ++ "more"

others :: Bool -> String
others b = pair b True ++ "others"

either' :: Bool -> Int -> String
either' b n = if b then pair b False else pair n 3
