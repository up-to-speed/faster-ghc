{-# LANGUAGE TemplateHaskell #-}
module SpliceInType where

import Language.Haskell.TH

f :: Int -> $(fail "no type")
f = undefined

g :: $(error "none here either")
g = undefined
