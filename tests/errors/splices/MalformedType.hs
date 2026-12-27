{-# LANGUAGE TemplateHaskell #-}

module MalformedType where

import Language.Haskell.TH

f :: $(forallT [] (cxt []) (conT ''Int) `appT` conT ''Int)
f = 1
