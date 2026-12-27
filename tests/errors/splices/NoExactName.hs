{-# LANGUAGE TemplateHaskell #-}

module NoExactName where

import Language.Haskell.TH

f = $(newName "x" >>= varE)
