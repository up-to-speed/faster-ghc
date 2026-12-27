{-# LANGUAGE TemplateHaskell #-}
-- | `reify` of a name that isn't there.
module SpliceReify where

import Language.Haskell.TH

text :: String
text = $(reify (mkName "nowhere") >>= stringE . show)
