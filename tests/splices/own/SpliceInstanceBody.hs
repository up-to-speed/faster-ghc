{-# LANGUAGE TemplateHaskell #-}
-- | What can't stand in an instance. GHC names all of it, and shows only the declaration that has it.
module SpliceInstanceBody where

import Language.Haskell.TH

data Colour = Red | Green

sequence
  [ tySynD (mkName "Name") [] [t| String |]
  , instanceD (pure []) [t| Show Colour |]
      [ funD 'show [clause [wildP] (normalB [| "a colour" |]) []]
      , tySynD (mkName "Shade") [] [t| Colour |]
      , dataD (pure []) (mkName "Tone") [] Nothing [normalC (mkName "Dark") [], normalC (mkName "Light") []] []
      ]
  , tySynD (mkName "Other") [] [t| String |]
  ]
