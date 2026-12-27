{-# LANGUAGE TemplateHaskell #-}

module IllegalDeclaration where

import Language.Haskell.TH

f = $(letE [dataD (cxt []) (mkName "T") [] Nothing [] []] (litE (integerL 1)))
