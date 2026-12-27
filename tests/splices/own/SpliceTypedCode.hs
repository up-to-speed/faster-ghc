{-# LANGUAGE TemplateHaskell #-}
-- | Code that isn't Haskell from a typed splice.
module SpliceTypedCode where

import Language.Haskell.TH
import Language.Haskell.TH.Syntax

answer :: Maybe Int
answer = $$(unsafeCodeCoerce (appE (conE (mkName "Just")) (varE (mkName "Answer"))))
