{-# LANGUAGE TemplateHaskell #-}

module CannotReifyInstance where

import Language.Haskell.TH

f = $(reifyInstances ''Int [] >> [| 1 |])
