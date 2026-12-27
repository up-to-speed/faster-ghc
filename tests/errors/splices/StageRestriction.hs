{-# LANGUAGE TemplateHaskell #-}

module StageRestriction where

import Language.Haskell.TH

helper :: Q Exp
helper = [| 1 |]

f = $helper
