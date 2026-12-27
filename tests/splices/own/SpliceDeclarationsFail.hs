{-# LANGUAGE TemplateHaskell #-}
module SpliceDeclarationsFail where

import Language.Haskell.TH

before :: Int
before = 'c'

fail "no declarations"

after :: Int
after = 'd'
