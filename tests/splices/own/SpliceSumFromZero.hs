{-# LANGUAGE TemplateHaskell, UnboxedSums #-}
-- | Alternatives of a sum are counted from 1.
module SpliceSumFromZero where

import Language.Haskell.TH

first :: (# Int | Int #) -> Int
first $(unboxedSumP (varP (mkName "x")) 0 2) = x
first _ = 0
