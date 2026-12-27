{-# LANGUAGE TemplateHaskell, RecursiveDo #-}
-- | An `mdo` that ends with a `let`
module SpliceLastStatementOfMdo where

import Language.Haskell.TH

line :: IO String
line = $(mdoE
  [ bindS (varP (mkName "x")) [| getLine |]
  , letS [valD (varP (mkName "y")) (normalB (varE (mkName "x"))) []]
  ])
