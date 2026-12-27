{-# LANGUAGE TemplateHaskell #-}

module RecGadtNoCons where

import Language.Haskell.TH

$(pure <$> dataD (cxt []) (mkName "T") [] Nothing [recGadtC [] [] (conT (mkName "T"))] [])
