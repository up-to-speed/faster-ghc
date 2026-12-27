{-# LANGUAGE TemplateHaskell, MultiWayIf #-}

module MultiWayIfWithoutAlts where

import Language.Haskell.TH

f = $(multiIfE [])
