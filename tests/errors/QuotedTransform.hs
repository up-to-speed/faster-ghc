{-# LANGUAGE TemplateHaskellQuotes, TransformListComp #-}
module QuotedTransform where

import Language.Haskell.TH

statements :: Q Exp
statements = [| [ a | a <- [1, 2, 3], a > 1, then reverse, a < 3 ] |]
