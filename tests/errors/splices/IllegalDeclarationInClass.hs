{-# LANGUAGE TemplateHaskell #-}

module IllegalDeclarationInClass where

import Language.Haskell.TH

$(pure <$> classD (cxt []) (mkName "C") [PlainTV (mkName "a") BndrReq] []
    [ tySynD (mkName "S") [] (conT ''Int)
    , dataD (cxt []) (mkName "T") [] Nothing [] [] ])
