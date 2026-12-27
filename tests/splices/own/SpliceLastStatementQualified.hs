{-# LANGUAGE TemplateHaskell, QualifiedDo #-}
-- | The same with the functions of a module
module SpliceLastStatementQualified where

import Language.Haskell.TH
import Language.Haskell.TH.Syntax (ModName (..))
import Prelude

line :: IO String
line = $(pure (DoE (Just (ModName "Prelude")) [BindS WildP (VarE 'getLine)]))
