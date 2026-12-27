{-# LANGUAGE TemplateHaskell #-}

module IllegalDataConstructorName where

import Language.Haskell.TH
import Language.Haskell.TH.Syntax

$(do
    Module p m <- thisModule
    let c = Name (mkOccName "C") (NameG VarName p m)
    pure [DataD [] (mkName "T") [] Nothing [NormalC c []] []])
