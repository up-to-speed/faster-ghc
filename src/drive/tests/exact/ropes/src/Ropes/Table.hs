-- | What a splice in "Ropes.Spliced" runs.
module Ropes.Table (table) where

import Language.Haskell.TH

table :: Integer -> Q Exp
table n = pure (ListE [LitE (IntegerL (i * i)) | i <- [1 .. n]])
