{-# LANGUAGE TemplateHaskell #-}
-- | A pattern with a constructor whose name can't be one.
module SplicePatternName where

import Language.Haskell.TH

value :: Maybe Int -> Int
value $(conP (mkName "just") [varP (mkName "x")]) = x
value _ = 0
