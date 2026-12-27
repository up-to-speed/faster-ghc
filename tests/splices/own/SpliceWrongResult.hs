{-# LANGUAGE TemplateHaskell #-}
-- | What a splice makes is checked like code that somebody wrote.
module SpliceWrongResult where

import Language.Haskell.TH

one, two :: Int
one = $(litE (stringL "x"))
two = $(varE (mkName "nowhere")) + 1
