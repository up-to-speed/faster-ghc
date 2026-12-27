{-# LANGUAGE TemplateHaskell #-}
-- | A new name that can't be a variable's: GHC shows new names with numbers. What the splice has reported comes first.
module SpliceNewName where

import Language.Haskell.TH

same :: Int -> Int
same = $(do
    name <- newName "Shape"
    reportError "a strange name"
    lamE [varP name] (varE name))
