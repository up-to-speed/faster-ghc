{-# LANGUAGE TemplateHaskell #-}

module NonExactName where

import Language.Haskell.TH
import Language.Haskell.TH.Syntax

f = $(do
  d <- funD (mkName "g") [clause [] (normalB [| 1 |]) []]
  addTopDecls [d]
  [| 1 |])
