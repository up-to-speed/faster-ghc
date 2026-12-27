{-# LANGUAGE TemplateHaskellQuotes #-}
module QuotedWarning where

import Language.Haskell.TH

warned :: Q [Dec]
warned = [d|
    f, g :: Int
    f = 1
    g = 2
    {-# DEPRECATED f, g "Use neither." #-}
  |]
