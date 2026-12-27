{-# LANGUAGE TemplateHaskellQuotes, NPlusKPatterns #-}
module QuotedPattern where

import Language.Haskell.TH

fine :: Q Exp
fine = [| \x -> case x of { -1 -> "minus one"; _ -> "other" } |]

pattern :: Q Exp
pattern = [| \x -> case x of { (n + 3) -> n; _ -> 0 } |]
