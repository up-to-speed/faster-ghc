{-# LANGUAGE TemplateHaskell #-}
module Pack where

import Language.Haskell.TH

version :: Q Exp
version = stringE "first"
