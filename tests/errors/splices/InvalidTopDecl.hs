{-# LANGUAGE TemplateHaskell #-}

module InvalidTopDecl where

import Language.Haskell.TH
import Language.Haskell.TH.Syntax

f = $(do
  d <- classD (cxt []) (mkName "C") [] [] []
  addTopDecls [d]
  [| 1 |])
