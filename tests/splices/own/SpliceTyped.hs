{-# LANGUAGE TemplateHaskell #-}
module SpliceTyped where

import Language.Haskell.TH.Syntax

answer :: Int
answer = 1 + $$(error "no answer")
