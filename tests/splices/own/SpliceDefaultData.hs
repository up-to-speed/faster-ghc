{-# LANGUAGE TemplateHaskell, TypeFamilies #-}
-- | An associated data type has no default.
module SpliceDefaultData where

import Language.Haskell.TH

return <$> classD (pure []) (mkName "Container") [plainTV (mkName "f")] []
  [ dataFamilyD (mkName "Key") [plainTV (mkName "f")] Nothing
  , dataInstD (pure []) (mkName "Key") [varT (mkName "f")] Nothing [normalC (mkName "NoKey") []] []
  ]
