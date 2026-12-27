{-# LANGUAGE TemplateHaskell #-}

module BadMethodErr where

import Language.Haskell.TH

data T = T

$(pure <$> instanceD (cxt []) (conT ''Eq `appT` conT ''T)
    [funD 'compare [clause [] (normalB (varE 'undefined)) []]])
