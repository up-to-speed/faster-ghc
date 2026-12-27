{-# LANGUAGE TemplateHaskell #-}

module TyThingUsedWrong where

import Language.Haskell.TH

f = $(do
  x <- newName "x"
  lamE [varP x] (sigE (varE x) (varT x)))
