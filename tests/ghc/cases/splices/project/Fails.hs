{-# LANGUAGE TemplateHaskell #-}
module Fails where

import Language.Haskell.TH
import Tools

wrong :: [String]
wrong = $(constructors ''String)

warned :: Int
warned = $(reportWarning "take care" >> [| 1 |])
