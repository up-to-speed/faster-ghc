{-# LANGUAGE TemplateHaskell, GADTs #-}
module SpliceNoRecord where

import Language.Haskell.TH

return <$> dataD (pure []) (mkName "Shape") [] Nothing
  [ recGadtC []
      [varBangType (mkName "side") (bangType (bang noSourceUnpackedness noSourceStrictness) (conT ''Int))]
      (conT (mkName "Shape"))
  ] []
