{-# LANGUAGE TemplateHaskell #-}
-- | A `do` that ends with a binding
module SpliceLastStatement where

import Language.Haskell.TH

line :: IO String
line = $(doE
  [ noBindS [| putStrLn "a line, please" |]
  , bindS (varP (mkName "x")) [| getLine |]
  ])
