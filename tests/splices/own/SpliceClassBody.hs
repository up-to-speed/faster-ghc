{-# LANGUAGE TemplateHaskell #-}
-- | What can't stand in a class
module SpliceClassBody where

import Language.Haskell.TH

return <$> classD (pure []) (mkName "Shape") [plainTV (mkName "a")] []
  [ sigD (mkName "area") (appT (appT arrowT (varT (mkName "a"))) (conT ''Double))
  , newtypeD (pure []) (mkName "Side") [] Nothing
      (normalC (mkName "Side") [bangType (bang noSourceUnpackedness noSourceStrictness) (conT ''Double)]) []
  ]
