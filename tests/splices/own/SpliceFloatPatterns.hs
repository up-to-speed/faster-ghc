{-# LANGUAGE LambdaCase, MagicHash, TemplateHaskell #-}
-- Patterns of unboxed floating point literals, which only splices can write: a search by halves, whatever the order of the patterns.
module SpliceFloatPatterns where

import GHC.Exts (Double#, Float#, Int#)
import Language.Haskell.TH

one, two, five, nine :: Double# -> Int#
one = $(pure (LamCaseE [Match (LitP (DoublePrimL 1.5)) (NormalB (LitE (IntPrimL 7))) [], Match WildP (NormalB (LitE (IntPrimL 0))) []]))
two = $(pure (LamCaseE ([Match (LitP (DoublePrimL n)) (NormalB (LitE (IntPrimL 7))) [] | n <- [2, 1]] ++ [Match WildP (NormalB (LitE (IntPrimL 0))) []])))
five = $(pure (LamCaseE ([Match (LitP (DoublePrimL n)) (NormalB (LitE (IntPrimL (truncate n)))) [] | n <- [5, 3, 1, 4, 2]] ++ [Match WildP (NormalB (LitE (IntPrimL 0))) []])))
nine = $(pure (LamCaseE ([Match (LitP (DoublePrimL (n / 8))) (NormalB (LitE (IntPrimL (truncate n)))) [] | n <- [-1, 7, 3, 1, 4, 8, 2, 0, 9]] ++ [Match WildP (NormalB (LitE (IntPrimL 0))) []])))

short :: Float# -> Int -> Int
short x n = $(caseE [| x |] ([match (litP (floatPrimL r)) (normalB [| n + 1 |]) [] | r <- [0.1, 0.5, 1e10]] ++ [match wildP (normalB [| n |]) []]))
