{-# LANGUAGE TemplateHaskell #-}

module NoUnitIdMatching where

import Language.Haskell.TH
import Language.Haskell.TH.Syntax

f = $(varE (Name (mkOccName "g") (NameG VarName (mkPkgName "nowhere-1.0") (mkModName "A"))))
