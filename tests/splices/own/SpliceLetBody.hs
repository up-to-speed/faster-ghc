{-# LANGUAGE TemplateHaskell #-}
-- | What can't stand in a `let`
module SpliceLetBody where

import Language.Haskell.TH

answer :: Int
answer = $(letE
  [ valD (varP (mkName "x")) (normalB [| 1 |]) []
  , tySynD (mkName "Name") [] (conT ''String)
  ] (varE (mkName "x")))
