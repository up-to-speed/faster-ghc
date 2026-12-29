{-# LANGUAGE TemplateHaskell #-}
module SpliceReify where

import Language.Haskell.TH

data Color = Red | Green

names :: [String]
names = $(do
  info <- reify ''Color
  case info of
    TyConI (NewtypeD _ _ _ _ _ _) -> listE []
    _ -> fail "Color isn't a newtype")
