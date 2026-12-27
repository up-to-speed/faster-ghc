{-# LANGUAGE TemplateHaskellQuotes #-}
module QuotedCostCentre where

import Language.Haskell.TH

expensive :: Q Exp
expensive = [| sum ({-# SCC "expensive" #-} [1 .. 100 :: Int]) |]
