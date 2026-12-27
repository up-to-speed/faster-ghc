{-# LANGUAGE TemplateHaskell, UnboxedSums #-}

module IllegalSumAlt where

import Language.Haskell.TH

f = $(unboxedSumE (litE (integerL 1)) 0 2)
