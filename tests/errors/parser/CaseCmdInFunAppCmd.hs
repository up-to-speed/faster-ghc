{-# LANGUAGE Arrows #-}

module CaseCmdInFunAppCmd where

import Control.Arrow

f :: () -> ()
f = proc x -> case x of { () -> returnA -< x } x
