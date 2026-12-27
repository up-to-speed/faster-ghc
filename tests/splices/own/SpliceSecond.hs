{-# LANGUAGE TemplateHaskell #-}
-- | Only the first of two wrong splices is told, with the errors before it.
module SpliceSecond where

import Language.Haskell.TH

zero, one, two :: Int
zero = nowhere
one = $(fail "first")
two = $(fail "second")
