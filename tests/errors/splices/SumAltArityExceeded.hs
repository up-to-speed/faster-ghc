{-# LANGUAGE TemplateHaskell, UnboxedSums #-}

module SumAltArityExceeded where

import Language.Haskell.TH

f = $(unboxedSumE (litE (integerL 1)) 3 2)
