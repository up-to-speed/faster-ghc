{-# LANGUAGE TemplateHaskell #-}

module InvalidCCallImpent where

import Language.Haskell.TH

$(pure <$> forImpD cCall safe "not a name ()" (mkName "f") (conT ''Int))
