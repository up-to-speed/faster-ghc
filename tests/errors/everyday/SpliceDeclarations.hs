{-# LANGUAGE TemplateHaskell #-}
module SpliceDeclarations where

import Language.Haskell.TH

before :: Int
before = after

$(return [])

after :: Int
after = 3

$(do
    d <- [d| twice :: Int -> Int; twice x = x ++ x |]
    return d)
