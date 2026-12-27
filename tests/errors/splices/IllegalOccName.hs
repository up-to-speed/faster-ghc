{-# LANGUAGE TemplateHaskell #-}

module IllegalOccName where

import Language.Haskell.TH

f = $(conE 'id)
