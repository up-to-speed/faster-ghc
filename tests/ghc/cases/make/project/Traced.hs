{-# LANGUAGE TemplateHaskell #-}
module Traced where

import Called
import Language.Haskell.TH

traced :: [String]
traced = [here, $(stringE . loc_filename =<< location)]
