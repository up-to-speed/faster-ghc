{-# LANGUAGE TemplateHaskell, TypeFamilies #-}

module IllegalDeclarationInInstance where

import Language.Haskell.TH

data T = T

$(pure <$> instanceD (cxt []) (conT ''Show `appT` conT ''T)
    [openTypeFamilyD (mkName "F") [] noSig Nothing])
