{-# LANGUAGE TemplateHaskell #-}
module SpliceInPattern where

import Language.Haskell.TH

f :: Maybe Int -> Int
f (Just $(fail "no pattern")) = 1
f _ = 2
