{-# LANGUAGE DeriveDataTypeable, TemplateHaskell #-}
module Kinds where

import Data.Data (Data)
import Language.Haskell.TH
import Language.Haskell.TH.Syntax

data Mark = Mark { level :: Int, about :: [String] } | None deriving (Show, Data)

-- | What the annotations of three types say, as a text
said :: AnnLookup -> Q Exp
said target = do
  marks <- reifyAnnotations target
  texts <- reifyAnnotations target
  signs <- reifyAnnotations target
  stringE (show (marks :: [Mark], texts :: [String], signs :: [Char]))
