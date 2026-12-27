{-# LANGUAGE TemplateHaskellQuotes #-}
module QuotedMinimal where

import Language.Haskell.TH

minimal :: Q [Dec]
minimal = [d|
    class Shape a where
      area, size :: a -> Double
      area = size
      size = area
      {-# MINIMAL area | size #-}
  |]
