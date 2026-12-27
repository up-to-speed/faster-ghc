{-# LANGUAGE TemplateHaskell #-}
module SpliceTypedFails where

import Language.Haskell.TH.Syntax

answer :: Int
answer = 1 + $$(unsafeCodeCoerce (fail "no answer"))

other :: Int
other = 'c'
