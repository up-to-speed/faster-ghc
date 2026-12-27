{-# LANGUAGE TemplateHaskell #-}

module CannotMixGADTConsWith98Cons where

import Language.Haskell.TH

$(pure <$> dataD (cxt []) (mkName "T") [] Nothing
    [normalC (mkName "A") [], gadtC [mkName "B"] [] (conT (mkName "T"))] [])
