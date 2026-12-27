{-# LANGUAGE TemplateHaskell, LambdaCase #-}

module CasesExprWithoutAlts where

import Language.Haskell.TH

f = $(lamCasesE [])
