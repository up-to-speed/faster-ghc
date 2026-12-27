{-# LANGUAGE TemplateHaskell, NPlusKPatterns #-}

module NotYetHandledByTHPattern where

import Language.Haskell.TH

x :: Q Exp
x = [| \(n + 1) -> n |]
