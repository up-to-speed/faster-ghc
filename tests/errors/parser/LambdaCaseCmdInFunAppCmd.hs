{-# LANGUAGE Arrows, LambdaCase #-}

module LambdaCaseCmdInFunAppCmd where

import Control.Arrow

f :: () -> ()
f = proc x -> \case { () -> returnA -< x } x
