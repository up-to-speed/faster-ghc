{-# LANGUAGE TemplateHaskell #-}
-- | What finalizers add counts as well as what stands in the file: the module exports it.
module Late (late, number) where

import Language.Haskell.TH.Syntax

number :: Int
number = $(do
  addModFinalizer (addTopDecls =<< [d| late x = x + (2 :: Int); hidden = late 1 |])
  addModFinalizer (addTopDecls =<< [d| later = 'c' |])
  [| 1 |])
