{-# LANGUAGE TemplateHaskell #-}
-- | Several errors of one splice, a warning among them. The splice goes on after each, and gives something in the end.
module SpliceReports where

import Language.Haskell.TH

answer :: Int
answer = $(do
    reportError "first"
    reportWarning "careful"
    reportError "second,\n  with two lines"
    [| 1 |])
