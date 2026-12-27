{-# LANGUAGE TemplateHaskell, LambdaCase #-}
module SpliceNoCases where

import Language.Haskell.TH

answer :: Int -> Int -> Int
answer = $(lamCasesE [])
