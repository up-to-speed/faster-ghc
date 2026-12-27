{-# LANGUAGE TemplateHaskellQuotes, ForeignFunctionInterface #-}
module QuotedExport where

import Language.Haskell.TH

exported :: Q [Dec]
exported = [d|
    double :: Int -> Int
    double x = 2 * x
    foreign export ccall "c_double" double :: Int -> Int
  |]
