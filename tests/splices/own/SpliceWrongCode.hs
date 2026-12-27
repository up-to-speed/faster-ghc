{-# LANGUAGE TemplateHaskell #-}
-- | The splice's own code is wrong.
module SpliceWrongCode where

import Language.Haskell.TH

one, two, three :: Int
one = $(litE "x")
two = $(litE)
three = $(litF (integerL 3))
