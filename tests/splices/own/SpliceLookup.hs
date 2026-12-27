{-# LANGUAGE TemplateHaskell #-}
module SpliceLookup where

import Data.Maybe (fromJust)
import Language.Haskell.TH

answer :: Int
answer = $(varE . fromJust =<< lookupValueName "nowhere")
