{-# LANGUAGE TemplateHaskell, UnboxedSums #-}

module IllegalSumArity where

import Language.Haskell.TH

f :: $(unboxedSumT 1 `appT` conT ''()) -> Int
f _ = 42
