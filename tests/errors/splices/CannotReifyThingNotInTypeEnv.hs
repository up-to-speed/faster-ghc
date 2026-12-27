{-# LANGUAGE TemplateHaskell #-}

module CannotReifyThingNotInTypeEnv where

import Language.Haskell.TH

f = $(reify 'g >> [| 1 |])

g = 2
