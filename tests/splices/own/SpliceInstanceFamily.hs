{-# LANGUAGE TemplateHaskell, TypeFamilies #-}
-- | A type family can't be declared in an instance.
module SpliceInstanceFamily where

import Language.Haskell.TH

data Colour = Red | Green

return <$> instanceD (pure []) [t| Show Colour |]
  [ openTypeFamilyD (mkName "Part") [plainTV (mkName "a")] noSig Nothing
  , dataFamilyD (mkName "Whole") [plainTV (mkName "a")] Nothing
  ]
