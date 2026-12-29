{-# LANGUAGE TemplateHaskell #-}
module SpliceUse where

import Language.Haskell.TH

power :: Int -> Q Exp
power 0 = [| const 1 |]
power n = [| \x -> x * $(power (n - 1)) x |]

cube :: Int -> Int
cube = $(power 3)
