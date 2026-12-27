{-# LANGUAGE TemplateHaskellQuotes, LinearTypes, GADTs #-}
module QuotedLinear where

import Language.Haskell.TH

linear :: Q [Dec]
linear = [d| data Once where { Once :: Int -> Bool %1 -> Once } |]
