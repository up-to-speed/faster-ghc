{-# LANGUAGE TemplateHaskell, UnboxedSums #-}
-- | The third of two alternatives
module SpliceSum where

import Language.Haskell.TH

third :: Int -> (# Int | Int #)
third x = $(unboxedSumE [| x |] 3 2)
