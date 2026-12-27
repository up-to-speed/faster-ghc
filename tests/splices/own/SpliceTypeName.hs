{-# LANGUAGE TemplateHaskell #-}
-- | A splice makes a type constructor whose name can't be one.
module SpliceTypeName where

import Language.Haskell.TH

size :: $(conT (mkName "int")) -> Int
size _ = 0
