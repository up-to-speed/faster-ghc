{-# LANGUAGE TemplateHaskellQuotes #-}
module Splices2 where

import Language.Haskell.TH

f :: Int
f = $(litE (integerL 3))

g :: Int
g = $$(undefined)

q :: Q Exp
q = [| $(litE (integerL 3)) + missing |]
