{-# LANGUAGE TemplateHaskell #-}
module SpliceOddName where
-- Nothing has an empty name.
import Language.Haskell.TH

x :: Int
x = $(reify (mkName "") >> [| 1 |])
