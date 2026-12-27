{-# LANGUAGE TemplateHaskell #-}

module CannotReifyOutOfScopeThing where

import Language.Haskell.TH

f = $(reify (mkName "unknown") >> [| 1 |])
