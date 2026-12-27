{-# LANGUAGE TemplateHaskell, TypeFamilies #-}

module AssocDefaultNotAssoc where

import GHC.Generics
import Language.Haskell.TH

$(pure <$> classD (cxt []) (mkName "C") [PlainTV (mkName "a") BndrReq] []
    [tySynInstD (tySynEqn Nothing (conT ''Rep `appT` varT (mkName "a")) (conT ''Maybe))])
