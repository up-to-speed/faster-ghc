{-# LANGUAGE TemplateHaskell #-}

module GadtNoCons where

import Language.Haskell.TH

$(pure <$> dataD (cxt []) (mkName "T") [] Nothing [gadtC [] [] (conT (mkName "T"))] [])
