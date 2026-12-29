{-# LANGUAGE TemplateHaskell #-}
module Bare where

one :: Int
one = 1

$(pure [])

two :: Int
two = one + one
