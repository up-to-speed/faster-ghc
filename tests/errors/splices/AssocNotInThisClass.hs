{-# LANGUAGE TemplateHaskell, TypeFamilies #-}

module AssocNotInThisClass where

import GHC.Generics
import Language.Haskell.TH

data T = T

$(pure <$> instanceD (cxt []) (conT ''Eq `appT` conT ''T)
    [tySynInstD (tySynEqn Nothing (conT ''Rep `appT` conT ''T) (conT ''Maybe))])
