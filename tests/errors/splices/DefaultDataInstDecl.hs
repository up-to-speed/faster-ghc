{-# LANGUAGE TemplateHaskell, TypeFamilies #-}

module DefaultDataInstDecl where

import Language.Haskell.TH

data family F a

$(pure <$> classD (cxt []) (mkName "C") [PlainTV (mkName "a") BndrReq] []
    [dataInstD (cxt []) ''F [varT (mkName "a")] Nothing [] []])
