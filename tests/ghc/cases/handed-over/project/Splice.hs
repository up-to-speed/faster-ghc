{-# LANGUAGE TemplateHaskell #-}
module Splice where
import Language.Haskell.TH
f :: Int
f = $(litE (integerL 7))
