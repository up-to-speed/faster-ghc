{-# LANGUAGE TemplateHaskell #-}

module FailedToLookupThInstName where

import Language.Haskell.TH

data T = T

$(do
  t <- [t| Show T |]
  putDoc (InstDoc t) "Shows it."
  pure [])
