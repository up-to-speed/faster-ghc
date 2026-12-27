{-# LANGUAGE TemplateHaskell, Arrows #-}

module NotYetHandledByTHExpression where

import Control.Arrow
import Language.Haskell.TH

x :: Q Exp
x = [| proc y -> returnA -< y |]
