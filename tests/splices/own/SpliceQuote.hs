{-# LANGUAGE TemplateHaskell #-}
-- | A quotation with a wrong name, and one with a wrong type.
module SpliceQuote where

import Language.Haskell.TH.Syntax

one :: Q Exp
one = [| nowhere + 1 |]

two :: Code Q Int
two = [|| 'c' ||]
