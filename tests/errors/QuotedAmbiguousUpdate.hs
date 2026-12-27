{-# LANGUAGE TemplateHaskellQuotes, DuplicateRecordFields #-}
module QuotedAmbiguousUpdate where

import Language.Haskell.TH

data S = MkS { x :: Int, y :: Bool }
data T = MkT { x :: Int }

update :: Q Exp
update = [| (MkS 3 True) { x = 3 } |]
