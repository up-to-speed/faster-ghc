{-# LANGUAGE TemplateHaskell #-}

module IllegalLastStatement where

import Language.Haskell.TH

f = $(doE [bindS wildP (varE 'getLine)])
