{-# LANGUAGE TemplateHaskell, GADTs #-}
module SpliceNoConstructor where

import Language.Haskell.TH

return <$> dataD (pure []) (mkName "Shape") [] Nothing [gadtC [] [] (conT (mkName "Shape"))] []
