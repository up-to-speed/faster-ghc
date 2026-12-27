{-# LANGUAGE TemplateHaskell #-}
-- | A field with a name in capitals: GHC names its constructor.
module SpliceFieldName where

import Language.Haskell.TH

return <$> dataD (pure []) (mkName "Point") [] Nothing
  [ recC (mkName "Point")
      [ varBangType (mkName name) (bangType (bang noSourceUnpackedness noSourceStrictness) (conT ''Int))
      | name <- ["left", "Top"] ]
  ] []
