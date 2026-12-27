{-# LANGUAGE TemplateHaskell #-}

module NestedTHBrackets where

f = [| [| 'r' |] |]
