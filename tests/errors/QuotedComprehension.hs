{-# LANGUAGE TemplateHaskellQuotes, MonadComprehensions #-}
module QuotedComprehension where

import Language.Haskell.TH

comprehension :: Q Exp
comprehension = [| [(x, y) | x <- Just 1, y <- Just 'a'] |]
