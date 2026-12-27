{-# LANGUAGE TemplateHaskellQuotes #-}
module QuotedPragma where

import Language.Haskell.TH

pragma :: Q [Dec]
pragma = [d|
    f :: Int -> Int
    f x = x
    {-# SCC f #-}
  |]
