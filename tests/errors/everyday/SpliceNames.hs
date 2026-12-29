{-# LANGUAGE TemplateHaskell #-}
module SpliceNames where

import Language.Haskell.TH

a = $(varE 'missing)
b = $(varE (mkName "missing"))
c = $(conE ''Maybe)
d = ''maybe
