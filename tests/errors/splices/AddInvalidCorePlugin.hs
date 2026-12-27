{-# LANGUAGE TemplateHaskell #-}

module AddInvalidCorePlugin where

import Language.Haskell.TH.Syntax

f = $(addCorePlugin "AddInvalidCorePlugin" >> [| 1 |])
