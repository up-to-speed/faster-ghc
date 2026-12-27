{-# LANGUAGE TemplateHaskell #-}

module IllegalLastStatementInComprehension where

import Language.Haskell.TH

f = $(compE [noBindS (varE 'getLine), bindS wildP (varE 'getLine)])
